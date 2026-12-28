import 'dart:async';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:edu_flow/core/constants/app_constants.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/downloads/presentation/controllers/download_controller.dart';
import 'package:edu_flow/features/player/data/models/playback_model.dart';
import 'package:edu_flow/features/player/data/repositories/player_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

class LessonPlayerController extends GetxController with WidgetsBindingObserver {
  final LessonModel initialLesson;
  final CourseModel course;
  final PlayerRepository _repository;

  LessonPlayerController({
    required this.initialLesson,
    required this.course,
    required PlayerRepository repository,
  }) : _repository = repository;

  final Rxn<LessonModel> lesson = Rxn<LessonModel>();
  final Rxn<PlaybackInfoModel> playbackInfo = Rxn<PlaybackInfoModel>();
  final RxBool isLoading = true.obs;
  final RxBool isRecoveringUrl = false.obs;
  final Rxn<ApiException> error = Rxn<ApiException>();

  // Progress tracking state
  final RxBool isCompleted = false.obs;
  final RxBool isSavingProgress = false.obs;
  final RxInt savedPositionSeconds = 0.obs;
  final RxString progressSyncLabel = 'Not saved yet'.obs;

  // Video player
  VideoPlayerController? videoController;
  ChewieController? chewieController;
  final RxBool isVideoReady = false.obs;
  final RxString streamMode = 'Adaptive HLS'.obs;

  // Audio podcast player
  AudioPlayer? audioPlayer;
  final RxBool isAudioReady = false.obs;
  final RxBool isAudioPlaying = false.obs;
  final Rx<Duration> audioPosition = Duration.zero.obs;
  final Rx<Duration> audioDuration = Duration.zero.obs;
  final RxDouble playbackSpeed = 1.0.obs;

  StreamSubscription<Duration>? _audioPosSub;
  StreamSubscription<Duration?>? _audioDurSub;
  StreamSubscription<PlayerState>? _audioStateSub;
  Timer? _periodicProgressTimer;

  int _lastKnownSeconds = 0;
  int _lastPersistedSeconds = -1;
  bool _wasVideoPlaying = false;
  bool _wasAudioPlaying = false;
  bool _triedDirectFallback = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    lesson.value = initialLesson;
    loadLesson();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(persistProgress(force: true));
    }
  }

  int get currentPositionSeconds {
    if (videoController != null && videoController!.value.isInitialized) {
      return videoController!.value.position.inSeconds;
    }
    if (audioPlayer != null) {
      return audioPosition.value.inSeconds;
    }
    return _lastKnownSeconds;
  }

  int get totalDurationSeconds {
    if (videoController != null && videoController!.value.isInitialized) {
      return videoController!.value.duration.inSeconds;
    }
    if (audioPlayer != null && audioDuration.value.inSeconds > 0) {
      return audioDuration.value.inSeconds;
    }
    return playbackInfo.value?.durationSeconds ??
        lesson.value?.durationSeconds ??
        0;
  }

  bool get isCurrentlyPlaying {
    if (videoController != null && videoController!.value.isInitialized) {
      return videoController!.value.isPlaying;
    }
    return isAudioPlaying.value;
  }

  Future<void> loadLesson() async {
    isLoading.value = true;
    error.value = null;
    _triedDirectFallback = false;

    try {
      final detailed = await _repository.fetchLessonDetail(initialLesson.id);
      if (detailed != null) {
        lesson.value = detailed;
      }

      final active = lesson.value ?? initialLesson;
      final localProgress = await _repository.getLocalProgress(active.id);
      _lastKnownSeconds = localProgress?.positionSeconds ?? 0;
      savedPositionSeconds.value = _lastKnownSeconds;
      isCompleted.value = localProgress?.isCompleted ?? false;
      if (localProgress != null) {
        progressSyncLabel.value = localProgress.isDirty
            ? 'Queued offline'
            : 'Synced';
      }

      if (active.isArticle) {
        streamMode.value = 'Offline-Ready Article';
        return;
      }

      // 100% Offline Playback: check local completed download first!
      if (Get.isRegistered<DownloadController>()) {
        final localFile = await Get.find<DownloadController>()
            .getCompletedLocalFile(active.id);
        if (localFile != null) {
          if (active.isAudio) {
            await _initLocalAudioPlayer(
              localFile,
              resumeAtSeconds: _lastKnownSeconds,
            );
          } else {
            await _initLocalVideoPlayer(
              localFile,
              resumeAtSeconds: _lastKnownSeconds,
            );
          }
          _startPeriodicProgressTimer();
          return;
        }
      }

      final info = await _repository.fetchPlaybackInfo(active.id);
      playbackInfo.value = info;

      final resumeSec = _lastKnownSeconds > info.resumeAtSeconds
          ? _lastKnownSeconds
          : info.resumeAtSeconds;
      _lastKnownSeconds = resumeSec;
      savedPositionSeconds.value = resumeSec;

      if (active.isAudio || info.kind == 'audio') {
        await _initAudioPlayer(info, resumeAtSeconds: resumeSec);
      } else {
        await _initVideoPlayer(info, resumeAtSeconds: resumeSec);
      }

      _startPeriodicProgressTimer();
    } on ApiException catch (e) {
      error.value = e;
    } catch (_) {
      error.value = const ApiException(
        code: 'PLAYBACK_INIT_ERROR',
        message: 'Could not start playback. Check your connection and retry.',
      );
    } finally {
      isLoading.value = false;
    }
  }

  void _startPeriodicProgressTimer() {
    _periodicProgressTimer?.cancel();
    _periodicProgressTimer = Timer.periodic(
      AppConstants.progressSyncInterval,
      (_) {
        if (isCurrentlyPlaying) {
          unawaited(persistProgress());
        }
      },
    );
  }

  Future<void> persistProgress({
    bool? markCompleted,
    bool force = false,
  }) async {
    final active = lesson.value ?? initialLesson;
    final pos = currentPositionSeconds;
    final dur = totalDurationSeconds;
    final reachedEnd = dur > 0 && pos >= (dur * 0.9).floor();
    final completed = markCompleted ?? (isCompleted.value || reachedEnd);

    if (!force &&
        pos == _lastPersistedSeconds &&
        completed == isCompleted.value) {
      return;
    }

    _lastPersistedSeconds = pos;
    isSavingProgress.value = true;
    try {
      final result = await _repository.saveProgress(
        lessonId: active.id,
        courseId: course.id,
        positionSeconds: pos,
        completed: completed,
      );
      savedPositionSeconds.value = result.positionSeconds;
      isCompleted.value = result.completed;
      progressSyncLabel.value = result.syncedWithServer
          ? 'Synced'
          : 'Saved offline (queued)';
    } finally {
      isSavingProgress.value = false;
    }
  }

  Future<void> markLessonComplete() async {
    await persistProgress(markCompleted: true, force: true);
    Get.snackbar(
      'Lesson Completed',
      progressSyncLabel.value == 'Synced'
          ? 'Your progress is saved and synced.'
          : 'Saved locally — will sync automatically when back online.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _initLocalVideoPlayer(
    File file, {
    required int resumeAtSeconds,
  }) async {
    await _disposeVideoOnly();
    streamMode.value = 'Offline Downloaded Video';
    final vc = VideoPlayerController.file(file);
    await vc.initialize();

    if (resumeAtSeconds > 0 && resumeAtSeconds < vc.value.duration.inSeconds) {
      await vc.seekTo(Duration(seconds: resumeAtSeconds));
    }

    vc.addListener(_onVideoTick);
    videoController = vc;
    chewieController = ChewieController(
      videoPlayerController: vc,
      autoPlay: true,
      looping: false,
      allowFullScreen: true,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: const [0.75, 1.0, 1.25, 1.5, 2.0],
      aspectRatio: vc.value.aspectRatio > 0 ? vc.value.aspectRatio : 16 / 9,
    );
    isVideoReady.value = true;
  }

  Future<void> _initLocalAudioPlayer(
    File file, {
    required int resumeAtSeconds,
  }) async {
    await _disposeAudioOnly();
    streamMode.value = 'Offline Downloaded Audio';

    final player = AudioPlayer();
    audioPlayer = player;
    final dur = await player.setFilePath(file.path);
    audioDuration.value = dur ?? Duration.zero;
    if (resumeAtSeconds > 0) {
      await player.seek(Duration(seconds: resumeAtSeconds));
    }

    _audioPosSub = player.positionStream.listen((pos) {
      audioPosition.value = pos;
      _lastKnownSeconds = pos.inSeconds;
    });
    _audioDurSub = player.durationStream.listen((d) {
      if (d != null) audioDuration.value = d;
    });
    _audioStateSub = player.playerStateStream.listen((state) {
      final nowPlaying = state.playing;
      final completed = state.processingState == ProcessingState.completed;
      isAudioPlaying.value = nowPlaying;

      if ((_wasAudioPlaying && !nowPlaying) ||
          (completed && !isCompleted.value)) {
        unawaited(persistProgress(markCompleted: completed ? true : null));
      }
      _wasAudioPlaying = nowPlaying;
    });
    isAudioReady.value = true;
  }

  Future<void> _initVideoPlayer(
    PlaybackInfoModel info, {
    required int resumeAtSeconds,
    bool forceDirectUrl = false,
  }) async {
    await _disposeVideoOnly();
    final useHls = !forceDirectUrl && info.hasHls;
    final targetUrl = useHls ? info.hlsUrl!.trim() : info.url.trim();
    streamMode.value = useHls ? 'Adaptive HLS' : 'Direct Stream';

    final vc = VideoPlayerController.networkUrl(Uri.parse(targetUrl));
    try {
      await vc.initialize();
    } catch (_) {
      await vc.dispose();
      if (useHls && !_triedDirectFallback && info.url.trim().isNotEmpty) {
        _triedDirectFallback = true;
        await _initVideoPlayer(
          info,
          resumeAtSeconds: resumeAtSeconds,
          forceDirectUrl: true,
        );
        return;
      }
      rethrow;
    }

    if (resumeAtSeconds > 0 && resumeAtSeconds < vc.value.duration.inSeconds) {
      await vc.seekTo(Duration(seconds: resumeAtSeconds));
    }

    vc.addListener(_onVideoTick);
    videoController = vc;
    chewieController = ChewieController(
      videoPlayerController: vc,
      autoPlay: true,
      looping: false,
      allowFullScreen: true,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: const [0.75, 1.0, 1.25, 1.5, 2.0],
      aspectRatio: vc.value.aspectRatio > 0 ? vc.value.aspectRatio : 16 / 9,
    );
    isVideoReady.value = true;
  }

  void _onVideoTick() {
    final vc = videoController;
    if (vc == null) return;
    if (vc.value.isInitialized) {
      final posSec = vc.value.position.inSeconds;
      final durSec = vc.value.duration.inSeconds;
      _lastKnownSeconds = posSec;

      final nowPlaying = vc.value.isPlaying;
      final finished = durSec > 0 && posSec >= durSec;

      // Save immediately on pause or end of video
      if ((_wasVideoPlaying && !nowPlaying) || (finished && !isCompleted.value)) {
        unawaited(persistProgress(markCompleted: finished ? true : null));
      }
      _wasVideoPlaying = nowPlaying;
    }
    if (vc.value.hasError && !isRecoveringUrl.value) {
      recoverExpiredStream();
    }
  }

  Future<void> _initAudioPlayer(
    PlaybackInfoModel info, {
    required int resumeAtSeconds,
  }) async {
    await _disposeAudioOnly();
    streamMode.value = 'Audio Podcast';

    final player = AudioPlayer();
    audioPlayer = player;

    final targetUrl = info.url.trim().isNotEmpty
        ? info.url.trim()
        : info.preferredStreamUrl;
    final dur = await player.setUrl(targetUrl);
    audioDuration.value = dur ?? Duration(seconds: info.durationSeconds);

    if (resumeAtSeconds > 0) {
      await player.seek(Duration(seconds: resumeAtSeconds));
    }

    _audioPosSub = player.positionStream.listen((pos) {
      audioPosition.value = pos;
      _lastKnownSeconds = pos.inSeconds;
    });
    _audioDurSub = player.durationStream.listen((d) {
      if (d != null) audioDuration.value = d;
    });
    _audioStateSub = player.playerStateStream.listen((state) {
      final nowPlaying = state.playing;
      final completed = state.processingState == ProcessingState.completed;
      isAudioPlaying.value = nowPlaying;

      if ((_wasAudioPlaying && !nowPlaying) ||
          (completed && !isCompleted.value)) {
        unawaited(persistProgress(markCompleted: completed ? true : null));
      }
      _wasAudioPlaying = nowPlaying;
    });

    isAudioReady.value = true;
  }

  Future<void> recoverExpiredStream() async {
    if (isRecoveringUrl.value) return;
    isRecoveringUrl.value = true;
    final resumeAt = currentPositionSeconds;
    try {
      final active = lesson.value ?? initialLesson;
      final fresh = await _repository.fetchPlaybackInfo(active.id);
      playbackInfo.value = fresh;
      if (active.isAudio || fresh.kind == 'audio') {
        await _initAudioPlayer(fresh, resumeAtSeconds: resumeAt);
        await audioPlayer?.play();
      } else {
        await _initVideoPlayer(fresh, resumeAtSeconds: resumeAt);
      }
      error.value = null;
    } on ApiException catch (e) {
      error.value = e;
    } finally {
      isRecoveringUrl.value = false;
    }
  }

  Future<void> toggleAudioPlay() async {
    final player = audioPlayer;
    if (player == null) return;
    if (playbackInfo.value?.isUrlExpired ?? false) {
      await recoverExpiredStream();
      return;
    }
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
  }

  Future<void> seekAudioBy(int deltaSeconds) async {
    final player = audioPlayer;
    if (player == null) return;
    final target = audioPosition.value + Duration(seconds: deltaSeconds);
    final maxDur = audioDuration.value;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (maxDur > Duration.zero && target > maxDur ? maxDur : target);
    await player.seek(clamped);
  }

  Future<void> seekAudioTo(Duration position) async {
    await audioPlayer?.seek(position);
  }

  Future<void> cycleAudioSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(playbackSpeed.value) + 1) % speeds.length;
    playbackSpeed.value = speeds[nextIdx];
    await audioPlayer?.setSpeed(playbackSpeed.value);
  }

  Future<void> _disposeVideoOnly() async {
    isVideoReady.value = false;
    videoController?.removeListener(_onVideoTick);
    chewieController?.dispose();
    chewieController = null;
    await videoController?.dispose();
    videoController = null;
  }

  Future<void> _disposeAudioOnly() async {
    isAudioReady.value = false;
    await _audioPosSub?.cancel();
    await _audioDurSub?.cancel();
    await _audioStateSub?.cancel();
    await audioPlayer?.dispose();
    audioPlayer = null;
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _periodicProgressTimer?.cancel();
    if (_lastKnownSeconds > 0 || isCompleted.value) {
      unawaited(persistProgress(force: true));
    }
    _disposeVideoOnly();
    _disposeAudioOnly();
    super.onClose();
  }
}
