import 'package:chewie/chewie.dart';
import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/downloads/presentation/controllers/download_controller.dart';
import 'package:edu_flow/features/player/data/repositories/player_repository.dart';
import 'package:edu_flow/features/player/presentation/controllers/lesson_player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:get/get.dart';

class LessonPlayerView extends StatefulWidget {
  const LessonPlayerView({super.key});

  @override
  State<LessonPlayerView> createState() => _LessonPlayerViewState();
}

class _LessonPlayerViewState extends State<LessonPlayerView> {
  late final LessonModel _lesson;
  late final CourseModel _course;
  late final LessonPlayerController _controller;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map<String, dynamic>;
    _lesson = args['lesson'] as LessonModel;
    _course = args['course'] as CourseModel;
    _controller = Get.put(
      LessonPlayerController(
        initialLesson: _lesson,
        course: _course,
        repository: Get.find<PlayerRepository>(),
      ),
      tag: _lesson.id,
    );
  }

  @override
  void dispose() {
    Get.delete<LessonPlayerController>(tag: _lesson.id);
    super.dispose();
  }

  String _fmt(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_lesson.title, overflow: TextOverflow.ellipsis),
        actions: [
          Obx(() {
            if (_lesson.isArticle) return const SizedBox.shrink();
            return IconButton(
              onPressed: _controller.isRecoveringUrl.value
                  ? null
                  : _controller.recoverExpiredStream,
              tooltip: 'Refresh stream URL',
              icon: const Icon(Icons.refresh_rounded),
            );
          }),
        ],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading.value) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Preparing lesson...'),
                    ],
                  ),
                );
              }

              final err = _controller.error.value;
              if (err != null &&
                  !_controller.isVideoReady.value &&
                  !_controller.isAudioReady.value &&
                  !_lesson.isArticle) {
                return ErrorStateView.fromException(
                  err,
                  onRetry: _controller.loadLesson,
                );
              }

              final activeLesson = _controller.lesson.value ?? _lesson;

              return ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (activeLesson.isVideo) _buildVideoSection(),
                  if (activeLesson.isAudio) _buildAudioSection(activeLesson),
                  if (_controller.isRecoveringUrl.value)
                    Container(
                      color: AppColors.primarySoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: const Row(
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Refreshing signed stream without losing your spot...',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _controller.streamMode.value,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Lesson ${activeLesson.position}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          activeLesson.title,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_course.title} • ${_course.instructorName}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildProgressCard(activeLesson),
                        if (!activeLesson.isArticle) ...[
                          const SizedBox(height: 12),
                          _buildOfflineDownloadCard(activeLesson),
                        ],
                        if (activeLesson.isArticle) ...[
                          const SizedBox(height: 18),
                          const Divider(),
                          const SizedBox(height: 16),
                          _buildArticleSection(activeLesson),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoSection() {
    final chewie = _controller.chewieController;
    if (!_controller.isVideoReady.value || chewie == null) {
      return Container(
        height: 220,
        color: Colors.black,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: Colors.white),
      );
    }

    return Container(
      color: Colors.black,
      child: AspectRatio(
        aspectRatio: chewie.aspectRatio ?? 16 / 9,
        child: Chewie(controller: chewie),
      ),
    );
  }

  Widget _buildAudioSection(LessonModel activeLesson) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, Color(0xFF0F766E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.headphones_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            activeLesson.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Obx(() {
            final pos = _controller.audioPosition.value;
            final dur = _controller.audioDuration.value;
            final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds : 1;
            final curMs = pos.inMilliseconds.clamp(0, maxMs);

            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    value: curMs.toDouble(),
                    max: maxMs.toDouble(),
                    onChanged: (val) => _controller.seekAudioTo(
                      Duration(milliseconds: val.round()),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _fmt(pos),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        _fmt(dur),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _controller.cycleAudioSpeed,
                      child: Text(
                        '${_controller.playbackSpeed.value}x',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _controller.seekAudioBy(-10),
                      icon: const Icon(
                        Icons.replay_10_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        shape: const CircleBorder(),
                        padding: const EdgeInsets.all(14),
                      ),
                      onPressed: _controller.toggleAudioPlay,
                      child: Icon(
                        _controller.isAudioPlaying.value
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => _controller.seekAudioBy(10),
                      icon: const Icon(
                        Icons.forward_10_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildArticleSection(LessonModel activeLesson) {
    final markdown = activeLesson.content;
    if (markdown == null || markdown.trim().isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'Article content is not cached yet. Connect to the internet once while enrolled to download it for offline reading.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: MarkdownBody(
          data: markdown,
          selectable: true,
        ),
      ),
    );
  }

  Widget _buildOfflineDownloadCard(LessonModel activeLesson) {
    final downloads = Get.find<DownloadController>();

    return Obx(() {
      final item = downloads.getDownload(activeLesson.id);
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: (item?.isCompleted ?? false)
                      ? AppColors.successSoft
                      : AppColors.secondarySoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  (item?.isCompleted ?? false)
                      ? Icons.offline_pin_rounded
                      : Icons.download_for_offline_outlined,
                  size: 20,
                  color: (item?.isCompleted ?? false)
                      ? AppColors.success
                      : AppColors.secondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item == null
                          ? 'Save for Offline Study'
                          : (item.isCompleted
                                ? 'Available Offline'
                                : (item.isDownloading
                                      ? 'Downloading (${item.progressPercent}%)'
                                      : 'Paused (${item.progressPercent}%)')),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item == null
                          ? 'Resumable download (HTTP Range 206)'
                          : item.formattedProgress,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (item == null || item.isPaused || item.isFailed)
                FilledButton.tonal(
                  onPressed: () => downloads.startOrResumeDownload(
                    lesson: activeLesson,
                    course: _course,
                  ),
                  child: Text(
                    item != null && item.downloadedBytes > 0
                        ? 'Resume'
                        : 'Download',
                  ),
                )
              else if (item.isDownloading)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(84, 38),
                  ),
                  onPressed: () => downloads.pauseDownload(activeLesson.id),
                  child: const Text('Pause'),
                )
              else
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildProgressCard(LessonModel activeLesson) {
    return Obx(() {
      final completed = _controller.isCompleted.value;
      final savedSec = _controller.savedPositionSeconds.value;
      final syncLabel = _controller.progressSyncLabel.value;
      final isQueued = syncLabel.toLowerCase().contains('offline');

      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    completed
                        ? Icons.check_circle_rounded
                        : Icons.bookmark_added_outlined,
                    size: 18,
                    color: completed ? AppColors.success : AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      completed
                          ? 'Lesson Completed'
                          : (activeLesson.isArticle
                                ? 'Reading Progress'
                                : 'Saved at ${_fmt(Duration(seconds: savedSec))}'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isQueued
                          ? AppColors.warningSoft
                          : AppColors.successSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      syncLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isQueued ? AppColors.warning : AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (!activeLesson.isArticle) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _controller.isSavingProgress.value
                            ? null
                            : () => _controller.persistProgress(force: true),
                        icon: const Icon(Icons.save_outlined, size: 17),
                        label: const Text('Save Spot'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      style: completed
                          ? ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                            )
                          : null,
                      onPressed: _controller.isSavingProgress.value || completed
                          ? null
                          : _controller.markLessonComplete,
                      icon: Icon(
                        completed
                            ? Icons.check_rounded
                            : Icons.task_alt_rounded,
                        size: 18,
                      ),
                      label: Text(completed ? 'Completed' : 'Mark Complete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }
}
