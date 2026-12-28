import 'dart:async';

import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/features/quizzes/data/models/quiz_model.dart';
import 'package:edu_flow/features/quizzes/data/repositories/quiz_repository.dart';
import 'package:get/get.dart';

class QuizRunnerController extends GetxController {
  final QuizSummaryModel quiz;
  final QuizRepository _repository;

  QuizRunnerController({
    required this.quiz,
    required QuizRepository repository,
  }) : _repository = repository;

  final RxBool isLoading = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool isAutoSaving = false.obs;
  final RxString autoSaveStatus = 'Ready'.obs;
  final Rxn<QuizAttemptModel> attempt = Rxn<QuizAttemptModel>();
  final RxMap<String, List<int>> selectedAnswers = <String, List<int>>{}.obs;
  final RxInt remainingSeconds = 0.obs;
  final Rxn<ApiException> error = Rxn<ApiException>();

  Timer? _countdownTimer;
  Timer? _autoSaveDebounce;
  int _clockOffsetMs = 0;

  int get answeredCount =>
      selectedAnswers.values.where((list) => list.isNotEmpty).length;

  @override
  void onInit() {
    super.onInit();
    startOrResume();
  }

  Future<void> startOrResume() async {
    isLoading.value = true;
    error.value = null;
    try {
      final started = await _repository.startOrResumeAttempt(quiz.id);
      attempt.value = started;

      // Seed answers from server, then overlay any newer unsynced local draft
      final merged = <String, List<int>>{};
      for (final a in started.answers) {
        merged[a.questionId] = List<int>.from(a.selected);
      }
      final draft = await _repository.loadDraft(started.id);
      if (draft.isNotEmpty && started.isInProgress) {
        merged.addAll(draft);
      }
      selectedAnswers.assignAll(merged);

      if (started.serverTime != null) {
        _clockOffsetMs = QuizClockHelper.computeClockOffsetMs(
          serverTime: started.serverTime!,
        );
      }

      if (started.isInProgress && started.expiresAt != null) {
        _startCountdown(started.expiresAt!);
      }

      // Sync merged local draft back to server if needed
      if (draft.isNotEmpty && started.isInProgress) {
        unawaited(_flushAnswersToServer());
      }
    } on ApiException catch (e) {
      error.value = e;
    } finally {
      isLoading.value = false;
    }
  }

  void _startCountdown(DateTime expiresAt) {
    _countdownTimer?.cancel();
    remainingSeconds.value = QuizClockHelper.remainingSeconds(
      expiresAt: expiresAt,
      clockOffsetMs: _clockOffsetMs,
    );

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = QuizClockHelper.remainingSeconds(
        expiresAt: expiresAt,
        clockOffsetMs: _clockOffsetMs,
      );
      remainingSeconds.value = left;
      if (left <= 0) {
        timer.cancel();
        if (attempt.value?.isInProgress == true && !isSubmitting.value) {
          submit();
        }
      }
    });
  }

  void toggleOption(QuizQuestionModel question, int optionIndex) {
    final active = attempt.value;
    if (active == null || !active.isInProgress) return;

    final current = List<int>.from(selectedAnswers[question.id] ?? []);
    if (question.isMultiple) {
      if (current.contains(optionIndex)) {
        current.remove(optionIndex);
      } else {
        current.add(optionIndex);
      }
      current.sort();
    } else {
      current
        ..clear()
        ..add(optionIndex);
    }

    selectedAnswers[question.id] = current;
    selectedAnswers.refresh();

    // Always persist locally immediately so unstable networks never wipe answers
    unawaited(
      _repository.saveDraft(
        attemptId: active.id,
        quizId: quiz.id,
        selectedMap: Map<String, List<int>>.from(selectedAnswers),
        expiresAt: active.expiresAt,
        clockOffsetMs: _clockOffsetMs,
      ),
    );
    autoSaveStatus.value = 'Saved locally...';

    _autoSaveDebounce?.cancel();
    _autoSaveDebounce = Timer(
      const Duration(milliseconds: 700),
      _flushAnswersToServer,
    );
  }

  List<QuizAnswerModel> _buildAnswerList() {
    return selectedAnswers.entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => QuizAnswerModel(questionId: e.key, selected: e.value))
        .toList();
  }

  Future<void> _flushAnswersToServer() async {
    final active = attempt.value;
    if (active == null || !active.isInProgress) return;
    isAutoSaving.value = true;
    try {
      await _repository.saveAnswers(
        attemptId: active.id,
        answers: _buildAnswerList(),
      );
      autoSaveStatus.value = 'Auto-saved';
    } on ApiException catch (e) {
      if (e.isAttemptClosed) {
        final result = await _repository.getAttempt(active.id);
        attempt.value = result;
        _countdownTimer?.cancel();
      } else {
        autoSaveStatus.value = 'Saved locally (offline)';
      }
    } finally {
      isAutoSaving.value = false;
    }
  }

  Future<void> submit() async {
    final active = attempt.value;
    if (active == null || isSubmitting.value) return;

    _autoSaveDebounce?.cancel();
    isSubmitting.value = true;
    try {
      final graded = await _repository.submitAttempt(
        attemptId: active.id,
        answers: _buildAnswerList(),
      );
      attempt.value = graded;
      _countdownTimer?.cancel();
      autoSaveStatus.value = 'Submitted';
    } on ApiException catch (e) {
      Get.snackbar(
        'Submit interrupted',
        '${e.message} Your answers remain saved locally—tap Submit again.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    _countdownTimer?.cancel();
    _autoSaveDebounce?.cancel();
    super.onClose();
  }
}
