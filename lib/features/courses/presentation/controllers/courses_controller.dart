import 'dart:async';

import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:get/get.dart';

class CoursesController extends GetxController {
  final CoursesRepository _repository;
  final SyncService _syncService;

  CoursesController({
    required CoursesRepository repository,
    required SyncService syncService,
  }) : _repository = repository,
       _syncService = syncService;

  static const List<String> categories = [
    'All',
    'Mobile',
    'Programming',
    'Backend',
    'Design',
  ];

  static const List<String> levels = [
    'all',
    'beginner',
    'intermediate',
    'advanced',
  ];

  final RxList<CourseModel> courses = <CourseModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool isShowingCache = false.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'All'.obs;
  final RxString selectedLevel = 'all'.obs;
  final RxString selectedSort = 'newest'.obs;

  int _currentPage = 1;
  bool _hasNext = true;
  Timer? _debounce;
  Worker? _syncWorker;

  @override
  void onInit() {
    super.onInit();
    _syncWorker = ever<int>(_syncService.syncVersion, (_) => loadCourses());
    loadCourses();
  }

  Future<void> loadCourses() async {
    isLoading.value = true;
    _currentPage = 1;
    try {
      final result = await _repository.fetchCourses(
        page: 1,
        limit: 20,
        search: searchQuery.value,
        category: selectedCategory.value,
        level: selectedLevel.value,
        sort: selectedSort.value,
      );
      courses.assignAll(result.items);
      _hasNext = result.hasNext;
      isShowingCache.value = result.fromCache;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (isLoadingMore.value || !_hasNext || isShowingCache.value) return;
    isLoadingMore.value = true;
    try {
      final nextPage = _currentPage + 1;
      final result = await _repository.fetchCourses(
        page: nextPage,
        limit: 20,
        search: searchQuery.value,
        category: selectedCategory.value,
        level: selectedLevel.value,
        sort: selectedSort.value,
      );
      if (result.items.isNotEmpty) {
        _currentPage = nextPage;
        final existingIds = courses.map((c) => c.id).toSet();
        courses.addAll(result.items.where((c) => !existingIds.contains(c.id)));
      }
      _hasNext = result.hasNext;
    } finally {
      isLoadingMore.value = false;
    }
  }

  void onSearchChanged(String value) {
    searchQuery.value = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), loadCourses);
  }

  void selectCategory(String category) {
    if (selectedCategory.value == category) return;
    selectedCategory.value = category;
    loadCourses();
  }

  void selectLevel(String level) {
    if (selectedLevel.value == level) return;
    selectedLevel.value = level;
    loadCourses();
  }

  void selectSort(String sort) {
    if (selectedSort.value == sort) return;
    selectedSort.value = sort;
    loadCourses();
  }

  @override
  void onClose() {
    _debounce?.cancel();
    _syncWorker?.dispose();
    super.onClose();
  }
}
