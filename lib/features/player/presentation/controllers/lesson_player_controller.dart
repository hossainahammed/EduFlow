import 'dart:async';

import 'package:chewie/chewie.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/player/data/models/playback_model.dart';
import 'package:edu_flow/features/player/data/repositories/player_repository.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

class LessonPlayerController extends GetxController {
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

  int _lastKnownSeconds = 0;
  bool _triedDirectFallback = false;

  @override
  void onInit() {
    super.onInit();
    lesson.value = initialLesson;
    loadLesson();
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

      if (active.isArticle) {
        streamMode.value = 'Offline-Ready Article';
        return;
      }

      final info = await _repository.fetchPlaybackInfo(active.id);
      playbackInfo.value = info;

      final resumeSec = _lastKnownSeconds > info.resumeAtSeconds
          ? _lastKnownSeconds
          : info.resumeAtSeconds;
      _lastKnownSeconds = resumeSec;

      if (active.isAudio || info.kind == 'audio') {
        await _initAudioPlayer(info, resumeAtSeconds: resumeSec);
      } else {
        await _initVideoPlayer(info, resumeAtSeconds: resumeSec);
      }
    } on ApiException catch (e) {
      error.value = e;
    } catch (e) {
      error.value = ApiException(
        code: 'PLAYBACK_INIT_ERROR',
        message: 'Could not start playback. Check your connection and retry.',
      );
    } finally {
      isLoading.value = false;
    }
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
      // If HLS failed on device/network, seamlessly fallback to direct stream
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
      _lastKnownSeconds = vc.value.position.inSeconds;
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
    audioDuration.value =
        dur ?? Duration(seconds: info.durationSeconds);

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
      isAudioPlaying.value = state.playing;
    });

    isAudioReady.value = true;
  }

  /// Transparently refreshes signed playback URLs on `401 MEDIA_URL_EXPIRED`
  /// or stream expiry without losing the student's current playback timestamp.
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
    _disposeVideoOnly();
    _disposeAudioOnly();
    super.onClose();
  }
}
