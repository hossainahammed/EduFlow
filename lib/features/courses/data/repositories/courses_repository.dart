import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';

class CoursesPageResult {
  final List<CourseModel> items;
  final int page;
  final int totalPages;
  final bool hasNext;
  final bool fromCache;

  const CoursesPageResult({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.hasNext,
    required this.fromCache,
  });
}

class CoursesRepository {
  final ApiClient _apiClient;
  final LearningDao _learningDao;
  final ConnectivityService _connectivity;
  final SyncService _syncService;

  CoursesRepository({
    required ApiClient apiClient,
    required LearningDao learningDao,
    required ConnectivityService connectivity,
    required SyncService syncService,
  }) : _apiClient = apiClient,
       _learningDao = learningDao,
       _connectivity = connectivity,
       _syncService = syncService;

  Future<CoursesPageResult> fetchCourses({
    int page = 1,
    int limit = 20,
    String? search,
    String? category,
    String? level,
    String sort = 'newest',
  }) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(
          ApiEndpoints.courses,
          queryParameters: {
            'page': page,
            'limit': limit,
            if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
            if (category != null && category.isNotEmpty && category != 'All')
              'category': category,
            if (level != null && level.isNotEmpty && level != 'all')
              'level': level,
            'sort': sort,
          },
        );

        final rawList = response.data as List<dynamic>? ?? [];
        final courses = rawList
            .whereType<Map<String, dynamic>>()
            .map(CourseModel.fromJson)
            .toList();
        await _learningDao.upsertCourses(courses);

        final meta = response.meta ?? const <String, dynamic>{};
        return CoursesPageResult(
          items: courses,
          page: (meta['page'] as num?)?.toInt() ?? page,
          totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
          hasNext: meta['hasNext'] == true,
          fromCache: false,
        );
      } on ApiException {
        // Fallback seamlessly to local SQLite cache
      }
    }

    final cached = await _learningDao.queryCourses(
      search: search,
      category: category,
      level: level,
      sort: sort,
    );
    return CoursesPageResult(
      items: cached,
      page: 1,
      totalPages: 1,
      hasNext: false,
      fromCache: true,
    );
  }

  Future<List<EnrolledCourseSummary>> fetchMyCourses() async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(
          ApiEndpoints.myCourses,
          queryParameters: {'page': 1, 'limit': 50},
        );
        final rawList = response.data as List<dynamic>? ?? [];
        final summaries = <EnrolledCourseSummary>[];

        for (final item in rawList.whereType<Map<String, dynamic>>()) {
          final courseJson = item['course'] as Map<String, dynamic>?;
          final enrollJson = item['enrollment'] as Map<String, dynamic>?;
          if (courseJson == null) continue;

          final course = CourseModel.fromJson(
            courseJson,
          ).copyWith(isEnrolled: true);
          await _learningDao.upsertCourse(course);

          if (enrollJson != null) {
            final now = DateTime.now().toUtc().toIso8601String();
            await _learningDao.upsertEnrollment(
              id: enrollJson['id']?.toString() ?? course.id,
              courseId: course.id,
              rev: (enrollJson['rev'] as num?)?.toInt() ?? 0,
              createdAt: enrollJson['createdAt']?.toString() ?? now,
              updatedAt: enrollJson['updatedAt']?.toString() ?? now,
            );
          }

          final percent = (item['percent'] as num?)?.toInt() ?? 0;
          final progressMap = await _learningDao.getCourseProgressMap(
            course.id,
          );
          final completed = progressMap.values
              .where((p) => p.isCompleted)
              .length;
          summaries.add(
            EnrolledCourseSummary(
              course: course,
              percent: percent,
              completedLessons: completed,
              totalLessons: course.lessonCount,
            ),
          );
        }
        return summaries;
      } on ApiException {
        // Fallback cleanly to local enrolled cache
      }
    }
    return _learningDao.getEnrolledCourses();
  }

  Future<CourseModel?> fetchCourseDetail(String courseId) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(ApiEndpoints.courseById(courseId));
        final course = CourseModel.fromJson(
          response.data as Map<String, dynamic>,
        );
        await _learningDao.upsertCourse(course);
        return course;
      } on ApiException {
        // Fallback to cache
      }
    }
    return _learningDao.getCourseById(courseId);
  }

  Future<List<LessonModel>> fetchCourseLessons(String courseId) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(
          ApiEndpoints.courseLessons(courseId),
        );
        final list = (response.data as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(LessonModel.fromJson)
            .toList();
        await _learningDao.upsertLessons(list);
        return list;
      } on ApiException {
        // Fallback to cache
      }
    }
    return _learningDao.getLessonsForCourse(courseId);
  }

  Future<Map<String, LessonProgressModel>> fetchCourseProgress(
    String courseId,
  ) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(
          ApiEndpoints.courseProgress(courseId),
        );
        final data = response.data as Map<String, dynamic>? ?? {};
        final rawLessons = data['lessons'] as List<dynamic>? ?? [];
        for (final item in rawLessons.whereType<Map<String, dynamic>>()) {
          final parsed = LessonProgressModel.fromJson(
            item,
            courseId: courseId,
          );
          final existing = await _learningDao.getLessonProgress(
            parsed.lessonId,
          );
          if (existing == null || !existing.isDirty) {
            await _learningDao.upsertProgress(parsed);
          }
        }
      } on ApiException {
        // Keep local progress
      }
    }
    return _learningDao.getCourseProgressMap(courseId);
  }

  Future<bool> enrollFreeCourse(String courseId) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.post(
          ApiEndpoints.courseEnroll(courseId),
        );
        final data = response.data as Map<String, dynamic>? ?? {};
        final now = DateTime.now().toUtc().toIso8601String();
        await _learningDao.upsertEnrollment(
          id: data['id']?.toString() ?? courseId,
          courseId: courseId,
          rev: (data['rev'] as num?)?.toInt() ?? 0,
          createdAt: data['createdAt']?.toString() ?? now,
          updatedAt: data['updatedAt']?.toString() ?? now,
        );
        await fetchCourseLessons(courseId);
        return true;
      } on ApiException catch (e) {
        if (!e.isNetworkError) rethrow;
      }
    }

    // Offline-first fallback: queue enrollment.upsert in outbox!
    await _syncService.enqueueEnrollment(courseId);
    return false;
  }

  Future<void> leaveCourse(String courseId) async {
    await _apiClient.delete(ApiEndpoints.courseEnroll(courseId));
    await _learningDao.removeEnrollment(courseId);
  }

  Future<ContinueLearningItem?> getContinueLearning() {
    return _learningDao.getContinueLearningItem();
  }
}
