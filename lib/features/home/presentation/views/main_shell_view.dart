import 'package:flutter/material.dart';

import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';

class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _PlaceholderTab(
        icon: Icons.play_circle_outline_rounded,
        title: 'My Learning',
        subtitle: 'Continue Learning & enrolled courses will load here.',
      ),
      _PlaceholderTab(
        icon: Icons.explore_outlined,
        title: 'Explore Courses',
        subtitle: 'Browse, search, and filter all published courses.',
      ),
      _PlaceholderTab(
        icon: Icons.download_for_offline_outlined,
        title: 'Offline Downloads',
        subtitle: 'Manage resumable offline lessons and sync queue.',
      ),
      _PlaceholderTab(
        icon: Icons.person_outline_rounded,
        title: 'Profile & Devices',
        subtitle: 'Manage account, active sessions, and order history.',
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('EduFlow')),
      body: Column(
        children: [
          const OfflineBanner(),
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
