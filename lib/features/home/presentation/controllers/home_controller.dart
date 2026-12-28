import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  final CoursesRepository _coursesRepository;
  final LearningDao _learningDao;
  final SyncService _syncService;

  HomeController({
    required CoursesRepository coursesRepository,
    required LearningDao learningDao,
    required SyncService syncService,
  }) : _coursesRepository = coursesRepository,
       _learningDao = learningDao,
       _syncService = syncService;

  final RxBool isLoading = true.obs;
  final RxList<EnrolledCourseSummary> enrolledCourses =
      <EnrolledCourseSummary>[].obs;
  final RxList<CourseModel> recommendedCourses = <CourseModel>[].obs;
  final Rxn<ContinueLearningItem> continueItem = Rxn<ContinueLearningItem>();

  Worker? _syncWorker;

  int get totalCompletedLessons => enrolledCourses.fold<int>(
    0,
    (sum, item) => sum + item.completedLessons,
  );

  int get averageProgressPercent {
    if (enrolledCourses.isEmpty) return 0;
    final total = enrolledCourses.fold<int>(
      0,
      (sum, item) => sum + item.percent,
    );
    return (total / enrolledCourses.length).round().clamp(0, 100);
  }

  @override
  void onInit() {
    super.onInit();
    _syncWorker = ever<int>(
      _syncService.syncVersion,
      (_) => reloadLocalAndRemote(silent: true),
    );
    loadHome();
  }

  Future<void> loadHome() async {
    isLoading.value = true;
    try {
      await _loadData();
      await _syncService.syncAll();
      await _loadData();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> reloadLocalAndRemote({bool silent = false}) async {
    if (!silent) isLoading.value = true;
    try {
      await _loadData();
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  Future<void> _loadData() async {
    final enrolled = await _coursesRepository.fetchMyCourses();
    enrolledCourses.assignAll(enrolled);
    continueItem.value = await _coursesRepository.getContinueLearning();

    var cachedCatalog = await _learningDao.queryCourses(sort: 'popular');
    if (cachedCatalog.isEmpty) {
      final page = await _coursesRepository.fetchCourses(
        page: 1,
        limit: 10,
        sort: 'popular',
      );
      cachedCatalog = page.items;
    }
    final enrolledIds = enrolled.map((e) => e.course.id).toSet();
    recommendedCourses.assignAll(
      cachedCatalog.where((c) => !enrolledIds.contains(c.id)).take(6).toList(),
    );
  }

  @override
  void onClose() {
    _syncWorker?.dispose();
    super.onClose();
  }
}
