import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/core/widgets/sync_status_pill.dart';
import 'package:edu_flow/features/courses/presentation/views/explore_tab_view.dart';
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

  @override
  void initState() {
    super.initState();
    _syncService.syncAll();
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
      const _PlaceholderTab(
        icon: Icons.download_for_offline_outlined,
        title: 'Offline Downloads',
        subtitle: 'Resumable offline media downloads will appear here next.',
      ),
      const ProfileTabView(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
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
          ),
        ],
      ),
      body: Column(
        children: [
          Obx(
            () => OfflineBanner(pendingCount: _syncService.pendingCount.value),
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

class _PlaceholderTab extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _PlaceholderTab({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
