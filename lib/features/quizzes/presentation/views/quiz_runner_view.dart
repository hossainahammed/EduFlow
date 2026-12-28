import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/features/quizzes/data/models/quiz_model.dart';
import 'package:edu_flow/features/quizzes/data/repositories/quiz_repository.dart';
import 'package:edu_flow/features/quizzes/presentation/controllers/quiz_runner_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class QuizRunnerView extends StatefulWidget {
  const QuizRunnerView({super.key});

  @override
  State<QuizRunnerView> createState() => _QuizRunnerViewState();
}

class _QuizRunnerViewState extends State<QuizRunnerView> {
  late final QuizSummaryModel _quiz;
  late final QuizRunnerController _controller;

  @override
  void initState() {
    super.initState();
    _quiz = Get.arguments as QuizSummaryModel;
    _controller = Get.put(
      QuizRunnerController(
        quiz: _quiz,
        repository: Get.find<QuizRepository>(),
      ),
      tag: _quiz.id,
    );
  }

  @override
  void dispose() {
    Get.delete<QuizRunnerController>(tag: _quiz.id);
    super.dispose();
  }

  String _formatClock(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_quiz.title, overflow: TextOverflow.ellipsis),
        actions: [
          Obx(() {
            final att = _controller.attempt.value;
            if (att == null || !att.isInProgress || att.expiresAt == null) {
              return const SizedBox.shrink();
            }
            final secs = _controller.remainingSeconds.value;
            final urgent = secs <= 60;
            return Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: urgent ? AppColors.errorSoft : AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 15,
                    color: urgent ? AppColors.error : AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatClock(secs),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: urgent ? AppColors.error : AppColors.primary,
                    ),
                  ),
                ],
              ),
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
                return const Center(child: CircularProgressIndicator());
              }
              final err = _controller.error.value;
              final att = _controller.attempt.value;
              if (att == null) {
                return ErrorStateView(
                  message: err?.message ?? 'Could not start quiz attempt.',
                  requestId: err?.requestId,
                  onRetry: _controller.startOrResume,
                );
              }

              if (!att.isInProgress) {
                return _buildResultView(att);
              }

              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    color: AppColors.surfaceOf(context),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Answered ${_controller.answeredCount}/${att.questions.length}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          _controller.isAutoSaving.value
                              ? Icons.sync_rounded
                              : Icons.cloud_done_outlined,
                          size: 15,
                          color: AppColors.secondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _controller.autoSaveStatus.value,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: att.questions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final q = att.questions[index];
                        final selected =
                            _controller.selectedAnswers[q.id] ?? <int>[];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Q${index + 1} • ${q.points} pt${q.points == 1 ? '' : 's'}${q.isMultiple ? ' (Select all that apply)' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.secondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  q.text,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimaryOf(context),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ...List.generate(q.options.length, (optIdx) {
                                  final isChosen = selected.contains(optIdx);
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () =>
                                          _controller.toggleOption(q, optIdx),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isChosen
                                              ? AppColors.primarySoftOf(context)
                                              : AppColors.surfaceVariantOf(
                                                  context,
                                                ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isChosen
                                                ? AppColors.primaryOf(context)
                                                : Colors.transparent,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              q.isMultiple
                                                  ? (isChosen
                                                        ? Icons
                                                              .check_box_rounded
                                                        : Icons
                                                              .check_box_outline_blank_rounded)
                                                  : (isChosen
                                                        ? Icons
                                                              .radio_button_checked_rounded
                                                        : Icons
                                                              .radio_button_off_rounded),
                                              size: 20,
                                              color: isChosen
                                                  ? AppColors.primary
                                                  : AppColors.textMuted,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                q.options[optIdx],
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: isChosen
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color:
                                                      AppColors.textPrimaryOf(
                                                        context,
                                                      ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      child: ElevatedButton.icon(
                        onPressed: _controller.isSubmitting.value
                            ? null
                            : _controller.submit,
                        icon: _controller.isSubmitting.value
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline_rounded),
                        label: Text(
                          _controller.isSubmitting.value
                              ? 'Submitting...'
                              : 'Submit Exam',
                        ),
                      ),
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

  Widget _buildResultView(QuizAttemptModel att) {
    final passed = att.passed == true;
    final pct = att.percent ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: passed ? AppColors.successSoft : AppColors.errorSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    passed ? Icons.emoji_events_rounded : Icons.replay_rounded,
                    size: 40,
                    color: passed ? AppColors.success : AppColors.error,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  passed ? 'Congratulations! Passed' : 'Keep Practicing',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Score: ${att.score ?? 0}/${att.totalPoints ?? _quiz.totalPoints} ($pct%) • Pass mark: ${_quiz.passPercent}%',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Get.back(result: true),
                  child: const Text('Back to Course'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Answer Review',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        ...List.generate(att.questions.length, (i) {
          final q = att.questions[i];
          final correct = q.correct ?? <int>[];
          final chosen = att.answers
              .firstWhereOrNull((a) => a.questionId == q.id)
              ?.selected ??
              <int>[];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Q${i + 1}. ${q.text}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(q.options.length, (idx) {
                      final isRight = correct.contains(idx);
                      final isPicked = chosen.contains(idx);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(
                              isRight
                                  ? Icons.check_circle_rounded
                                  : (isPicked
                                        ? Icons.cancel_rounded
                                        : Icons.circle_outlined),
                              size: 16,
                              color: isRight
                                  ? AppColors.success
                                  : (isPicked
                                        ? AppColors.error
                                        : AppColors.textMuted),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                q.options[idx],
                                style: TextStyle(
                                  fontWeight: isRight || isPicked
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (q.explanation != null &&
                        q.explanation!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Explanation: ${q.explanation}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
