import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:edu_flow/features/courses/presentation/controllers/course_detail_controller.dart';
import 'package:edu_flow/features/quizzes/data/repositories/quiz_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CourseDetailView extends StatefulWidget {
  const CourseDetailView({super.key});

  @override
  State<CourseDetailView> createState() => _CourseDetailViewState();
}

class _CourseDetailViewState extends State<CourseDetailView> {
  late final String _courseId;
  late final CourseDetailController _controller;

  @override
  void initState() {
    super.initState();
    _courseId = Get.arguments?.toString() ?? '';
    _controller = Get.put(
      CourseDetailController(
        courseId: _courseId,
        repository: Get.find<CoursesRepository>(),
        quizRepository: Get.find<QuizRepository>(),
        syncService: Get.find<SyncService>(),
      ),
      tag: _courseId,
    );
  }

  @override
  void dispose() {
    Get.delete<CourseDetailController>(tag: _courseId);
    super.dispose();
  }

  String _formatDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return 'Read';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    if (mins == 0) return '${secs}s';
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  IconData _lessonIcon(String type) {
    switch (type) {
      case 'article':
        return Icons.article_outlined;
      case 'audio':
        return Icons.headphones_rounded;
      default:
        return Icons.play_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Course Details')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: Obx(() {
              if (_controller.isLoading.value &&
                  _controller.course.value == null) {
                return const Center(child: CircularProgressIndicator());
              }
              final err = _controller.error.value;
              final course = _controller.course.value;
              if (course == null) {
                return ErrorStateView(
                  message: err?.message ?? 'Course could not be loaded.',
                  requestId: err?.requestId,
                  onRetry: _controller.loadAll,
                );
              }

              return RefreshIndicator(
                onRefresh: _controller.loadAll,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Chip(label: Text(course.category)),
                                const SizedBox(width: 8),
                                Chip(
                                  label: Text(
                                    course.level[0].toUpperCase() +
                                        course.level.substring(1),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  course.isPaid ? '৳${course.price}' : 'Free',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: course.isPaid
                                        ? AppColors.warning
                                        : AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              course.title,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'By ${course.instructorName}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              course.description,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                            ),
                            if (course.isEnrolled) ...[
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Your Progress',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${_controller.completedLessons}/${_controller.lessons.length} lessons (${_controller.completionPercent}%)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: _controller.completionPercent / 100,
                                  minHeight: 8,
                                  backgroundColor: AppColors.surfaceVariant,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 16),
                              Obx(
                                () => ElevatedButton.icon(
                                  onPressed: _controller.isEnrolling.value
                                      ? null
                                      : () {
                                          if (course.isPaid) {
                                            Get.toNamed(
                                              AppRoutes.checkout,
                                              arguments: course,
                                            )?.then((unlocked) {
                                              if (unlocked == true) {
                                                _controller.loadAll();
                                              }
                                            });
                                          } else {
                                            _controller.enrollFree();
                                          }
                                        },
                                  icon: Icon(
                                    course.isPaid
                                        ? Icons.shopping_cart_checkout_rounded
                                        : Icons.add_task_rounded,
                                  ),
                                  label: Text(
                                    _controller.isEnrolling.value
                                        ? 'Enrolling...'
                                        : (course.isPaid
                                              ? 'Unlock Course — ৳${course.price}'
                                              : 'Enroll for Free'),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Lessons (${_controller.lessons.length})',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._controller.lessons.map((lesson) {
                      final progress = _controller.progressMap[lesson.id];
                      final unlocked =
                          !lesson.isLocked ||
                          lesson.isPreview ||
                          course.isEnrolled;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LessonTile(
                          lesson: lesson,
                          progress: progress,
                          unlocked: unlocked,
                          icon: _lessonIcon(lesson.type),
                          durationText: _formatDuration(lesson.durationSeconds),
                          onTap: () {
                            if (!unlocked) {
                              Get.snackbar(
                                'Lesson locked',
                                course.isPaid
                                    ? 'Purchase this course to unlock all lessons.'
                                    : 'Enroll for free to unlock this lesson.',
                                snackPosition: SnackPosition.BOTTOM,
                              );
                              return;
                            }
                            Get.toNamed(
                              AppRoutes.lessonPlayer,
                              arguments: {
                                'lesson': lesson,
                                'course': course,
                              },
                            )?.then((_) => _controller.loadAll(silent: true));
                          },
                        ),
                      );
                    }),
                    if (_controller.quizzes.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Exams & Quizzes (${_controller.quizzes.length})',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._controller.quizzes.map(
                        (quiz) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              onTap: () {
                                if (!course.isEnrolled) {
                                  Get.snackbar(
                                    'Enroll required',
                                    'Enroll in this course to attempt exams.',
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                                Get.toNamed(
                                  AppRoutes.quizRunner,
                                  arguments: quiz,
                                )?.then((_) => _controller.loadAll(silent: true));
                              },
                              leading: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: quiz.passed
                                      ? AppColors.successSoft
                                      : AppColors.warningSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  quiz.passed
                                      ? Icons.verified_rounded
                                      : Icons.quiz_outlined,
                                  color: quiz.passed
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                              title: Text(
                                quiz.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${quiz.questionCount} Qs • Pass ${quiz.passPercent}%'
                                '${quiz.bestPercent != null ? ' • Best: ${quiz.bestPercent}%' : ''}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  final LessonModel lesson;
  final LessonProgressModel? progress;
  final bool unlocked;
  final IconData icon;
  final String durationText;
  final VoidCallback onTap;

  const _LessonTile({
    required this.lesson,
    required this.progress,
    required this.unlocked,
    required this.icon,
    required this.durationText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final completed = progress?.isCompleted ?? false;
    final inProgress = (progress?.positionSeconds ?? 0) > 0 && !completed;

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: completed
                ? AppColors.successSoft
                : (unlocked ? AppColors.primarySoft : AppColors.surfaceVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            completed
                ? Icons.check_circle_rounded
                : (unlocked ? icon : Icons.lock_outline_rounded),
            color: completed
                ? AppColors.success
                : (unlocked ? AppColors.primary : AppColors.textMuted),
          ),
        ),
        title: Text(
          '${lesson.position}. ${lesson.title}',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: unlocked
                ? AppColors.textPrimaryOf(context)
                : AppColors.textMutedOf(context),
          ),
        ),
        subtitle: Row(
          children: [
            Text(
              '${lesson.type.toUpperCase()} • $durationText',
              style: const TextStyle(fontSize: 12),
            ),
            if (lesson.isPreview && !completed) ...[
              const SizedBox(width: 8),
              const Text(
                'PREVIEW',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.secondary,
                ),
              ),
            ],
            if (inProgress) ...[
              const SizedBox(width: 8),
              Text(
                '• ${progress!.positionSeconds}s saved',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
        trailing: Icon(
          unlocked ? Icons.chevron_right_rounded : Icons.lock_rounded,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}
