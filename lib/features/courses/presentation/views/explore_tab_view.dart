import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/features/courses/presentation/controllers/courses_controller.dart';
import 'package:edu_flow/features/courses/presentation/widgets/course_card.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ExploreTabView extends StatefulWidget {
  const ExploreTabView({super.key});

  @override
  State<ExploreTabView> createState() => _ExploreTabViewState();
}

class _ExploreTabViewState extends State<ExploreTabView> {
  final _controller = Get.find<CoursesController>();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 250) {
      _controller.loadMore();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: AppColors.surfaceOf(context),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: _controller.onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Search courses, topics, or instructors...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: Obx(
                    () => _controller.searchQuery.value.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              _controller.onSearchChanged('');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: CoursesController.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = CoursesController.categories[index];
                    return Obx(() {
                      final selected = _controller.selectedCategory.value == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) => _controller.selectCategory(cat),
                      );
                    });
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Obx(
                      () => _CompactFilterDropdown(
                        icon: Icons.tune_rounded,
                        value: _controller.selectedLevel.value,
                        items: CoursesController.levels
                            .map(
                              (l) => DropdownMenuItem(
                                value: l,
                                child: Text(
                                  l == 'all'
                                      ? 'All Levels'
                                      : l[0].toUpperCase() + l.substring(1),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) _controller.selectLevel(v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(
                      () => _CompactFilterDropdown(
                        icon: Icons.swap_vert_rounded,
                        value: _controller.selectedSort.value,
                        items: const [
                          DropdownMenuItem(
                            value: 'newest',
                            child: Text(
                              'Newest',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'popular',
                            child: Text(
                              'Popular',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'rating',
                            child: Text(
                              'Top Rated',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'title',
                            child: Text(
                              'A–Z Title',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) _controller.selectSort(v);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: Obx(() {
            if (_controller.isLoading.value && _controller.courses.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_controller.courses.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.search_off_rounded,
                        size: 44,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'No matching courses found',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          _controller.searchQuery.value = '';
                          _controller.selectedCategory.value = 'All';
                          _controller.selectedLevel.value = 'all';
                          _controller.loadCourses();
                        },
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: _controller.loadCourses,
              child: ListView.separated(
                controller: _scrollCtrl,
                padding: const EdgeInsets.all(16),
                itemCount:
                    _controller.courses.length +
                    (_controller.isLoadingMore.value ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  if (index >= _controller.courses.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final course = _controller.courses[index];
                  return CourseCard(
                    course: course,
                    onTap: () => Get.toNamed(
                      AppRoutes.courseDetail,
                      arguments: course.id,
                    ),
                  );
                },
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _CompactFilterDropdown extends StatelessWidget {
  final IconData icon;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  const _CompactFilterDropdown({
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariantOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textMutedOf(context)),
          const SizedBox(width: 6),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                isDense: true,
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textMutedOf(context),
                ),
                dropdownColor: AppColors.surfaceOf(context),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
