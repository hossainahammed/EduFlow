import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:edu_flow/features/quizzes/data/models/quiz_model.dart';
import 'package:edu_flow/features/quizzes/data/repositories/quiz_repository.dart';
import 'package:get/get.dart';

class CourseDetailController extends GetxController {
  final String courseId;
  final CoursesRepository _repository;
  final QuizRepository _quizRepository;
  final SyncService _syncService;

  CourseDetailController({
    required this.courseId,
    required CoursesRepository repository,
    required QuizRepository quizRepository,
    required SyncService syncService,
  }) : _repository = repository,
       _quizRepository = quizRepository,
       _syncService = syncService;

  final RxBool isLoading = true.obs;
  final RxBool isEnrolling = false.obs;
  final Rxn<CourseModel> course = Rxn<CourseModel>();
  final RxList<LessonModel> lessons = <LessonModel>[].obs;
  final RxList<QuizSummaryModel> quizzes = <QuizSummaryModel>[].obs;
  final RxMap<String, LessonProgressModel> progressMap =
      <String, LessonProgressModel>{}.obs;
  final Rxn<ApiException> error = Rxn<ApiException>();

  Worker? _syncWorker;

  int get completedLessons =>
      progressMap.values.where((p) => p.isCompleted).length;

  int get completionPercent {
    final total = lessons.length;
    if (total == 0) return 0;
    return ((completedLessons * 100) ~/ total).clamp(0, 100);
  }

  @override
  void onInit() {
    super.onInit();
    _syncWorker = ever<int>(_syncService.syncVersion, (_) => loadAll(silent: true));
    loadAll();
  }

  Future<void> loadAll({bool silent = false}) async {
    if (!silent) isLoading.value = true;
    error.value = null;
    try {
      final fetchedCourse = await _repository.fetchCourseDetail(courseId);
      final fetchedLessons = await _repository.fetchCourseLessons(courseId);
      final fetchedProgress = await _repository.fetchCourseProgress(courseId);
      course.value = fetchedCourse;
      lessons.assignAll(fetchedLessons);
      progressMap.assignAll(fetchedProgress);

      try {
        final fetchedQuizzes = await _quizRepository.fetchCourseQuizzes(
          courseId,
        );
        quizzes.assignAll(fetchedQuizzes);
      } on ApiException {
        // Quizzes stay hidden/cached if offline or course not enrolled
      }
    } on ApiException catch (e) {
      error.value = e;
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  Future<void> enrollFree() async {
    isEnrolling.value = true;
    try {
      final syncedNow = await _repository.enrollFreeCourse(courseId);
      if (course.value != null) {
        course.value = course.value!.copyWith(isEnrolled: true);
      }
      await loadAll(silent: true);
      Get.snackbar(
        syncedNow ? 'Enrolled!' : 'Queued offline',
        syncedNow
            ? 'All lessons are now unlocked for you.'
            : 'Enrollment saved locally and will sync when internet returns.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } on ApiException catch (e) {
      Get.snackbar(
        'Enrollment failed',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isEnrolling.value = false;
    }
  }

  @override
  void onClose() {
    _syncWorker?.dispose();
    super.onClose();
  }
}
