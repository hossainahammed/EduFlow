import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/app/theme/theme_controller.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/core/widgets/sync_status_pill.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
import 'package:edu_flow/features/courses/presentation/views/explore_tab_view.dart';
import 'package:edu_flow/features/downloads/presentation/views/downloads_tab_view.dart';
import 'package:edu_flow/features/home/presentation/views/home_tab_view.dart';
import 'package:edu_flow/features/profile/presentation/views/profile_tab_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _selectedIndex = 0;
  final _syncService = Get.find<SyncService>();
  final _connectivity = Get.find<ConnectivityService>();
  final _themeController = Get.find<ThemeController>();
  final _authController = Get.find<AuthController>();

  @override
  void initState() {
    super.initState();
    _syncService.syncAll();
  }

  String _initials(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'S';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['EduFlow', 'Explore Courses', 'Offline Library', 'Profile'];
    final tabs = [
      HomeTabView(
        onOpenExplore: () => setState(() => _selectedIndex = 1),
        onOpenDownloads: () => setState(() => _selectedIndex = 2),
      ),
      const ExploreTabView(),
      const DownloadsTabView(),
      const ProfileTabView(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
          Obx(
            () => IconButton(
              onPressed: _themeController.toggleDayNight,
              tooltip: _themeController.isDarkMode
                  ? 'Switch to Day mode'
                  : 'Switch to Night mode',
              icon: Icon(
                _themeController.isDarkMode
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 21,
              ),
            ),
          ),
          if (_selectedIndex == 2)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Obx(
                () => SyncStatusPill(
                  isOnline: _connectivity.isOnline.value,
                  isSyncing: _syncService.isSyncing.value,
                  pendingCount: _syncService.pendingCount.value,
                  onTap: () => _syncService.syncAll(),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 14, left: 4),
              child: Obx(() {
                final user = _authController.currentUser.value;
                final online = _connectivity.isOnline.value;
                final pending = _syncService.pendingCount.value;
                final dotColor = !online
                    ? AppColors.warning
                    : (pending > 0 ? AppColors.warning : AppColors.success);

                return GestureDetector(
                  onTap: () => setState(() => _selectedIndex = 3),
                  child: Tooltip(
                    message: online
                        ? (pending > 0
                              ? '$pending update(s) pending sync • Open Profile'
                              : 'Synced • Open Profile')
                        : 'Offline mode • Open Profile',
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primaryOf(
                                  context,
                                ).withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                            ),
                            child: Container(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.primary,
                                    AppColors.secondary,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initials(user?.name),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 1,
                            bottom: 1,
                            child: Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surfaceOf(context),
                                  width: 1.8,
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
            ),
        ],
      ),
      body: Column(
        children: [
          Obx(
            () => OfflineBanner(
              pendingCount: _syncService.pendingCount.value,
              onTapPending: () => setState(() => _selectedIndex = 2),
            ),
          ),
          Expanded(child: IndexedStack(index: _selectedIndex, children: tabs)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download_done_rounded),
            label: 'Downloads',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
