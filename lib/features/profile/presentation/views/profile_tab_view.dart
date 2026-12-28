import 'dart:math' as math;

import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/app/theme/theme_controller.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
import 'package:edu_flow/features/home/presentation/controllers/home_controller.dart';
import 'package:edu_flow/features/profile/presentation/controllers/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ProfileTabView extends StatefulWidget {
  const ProfileTabView({super.key});

  @override
  State<ProfileTabView> createState() => _ProfileTabViewState();
}

class _ProfileTabViewState extends State<ProfileTabView> {
  final _profileController = Get.find<ProfileController>();
  final _authController = Get.find<AuthController>();
  final _homeController = Get.find<HomeController>();
  final _syncService = Get.find<SyncService>();
  final _themeController = Get.find<ThemeController>();

  @override
  void initState() {
    super.initState();
    _profileController.refreshProfile();
  }

  void _showEditNameDialog() {
    final nameController = TextEditingController(
      text: _authController.currentUser.value?.name ?? '',
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Name'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Full name'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          Obx(
            () => FilledButton(
              onPressed: _profileController.isSaving.value
                  ? null
                  : () async {
                      final trimmed = nameController.text.trim();
                      if (trimmed.length < 2) return;
                      final ok = await _profileController.updateName(trimmed);
                      if (ok && ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: currentCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
                validator: (v) =>
                    (v ?? '').isEmpty ? 'Enter current password' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password (min 8 chars)',
                ),
                validator: (v) =>
                    (v?.length ?? 0) < 8 ? 'Min 8 characters required' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          Obx(
            () => FilledButton(
              onPressed: _profileController.isSaving.value
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final ok = await _profileController.changePassword(
                        currentPassword: currentCtrl.text,
                        newPassword: newCtrl.text,
                      );
                      if (ok && ctx.mounted) Navigator.pop(ctx);
                    },
              child: const Text('Update'),
            ),
          ),
        ],
      ),
    );
  }

  String _initialsFor(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'S';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _profileController.refreshProfile,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Upper airy centered profile header matching reference aesthetic
          Obx(() {
            final user = _authController.currentUser.value;
            final name = (user?.name.trim().isNotEmpty ?? false)
                ? user!.name.trim()
                : 'Student';
            final email = user?.email ?? 'Signed in';
            final role = (user?.role ?? 'student').toUpperCase();

            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                border: Border(
                  bottom: BorderSide(color: AppColors.borderOf(context)),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: Column(
                children: [
                  SizedBox(
                    height: 128,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Subtle floating decorative pastel dots (left & right)
                        const Positioned(
                          left: 26,
                          top: 28,
                          child: _Dot(size: 9, color: Color(0xFF94A3B8)),
                        ),
                        const Positioned(
                          left: 62,
                          top: 52,
                          child: _Dot(size: 6, color: Color(0xFFFCD34D)),
                        ),
                        const Positioned(
                          left: 20,
                          bottom: 24,
                          child: _Dot(size: 8, color: Color(0xFFFDE68A)),
                        ),
                        const Positioned(
                          right: 60,
                          top: 54,
                          child: _Dot(size: 6, color: Color(0xFFFDBA74)),
                        ),
                        const Positioned(
                          right: 22,
                          top: 24,
                          child: _Dot(size: 8, color: Color(0xFFFDE68A)),
                        ),
                        const Positioned(
                          right: 30,
                          bottom: 22,
                          child: _Dot(size: 9, color: Color(0xFF94A3B8)),
                        ),

                        // Centered avatar with segmented outer ring & edit badge
                        SizedBox(
                          width: 118,
                          height: 118,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(118, 118),
                                painter: _SegmentedAvatarRingPainter(
                                  ringColor: const Color(0xFFE2E8F0),
                                  accentColor: AppColors.primary.withValues(
                                    alpha: 0.28,
                                  ),
                                ),
                                child: Center(
                                  child: Container(
                                    width: 94,
                                    height: 94,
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
                                      _initialsFor(name),
                                      style: const TextStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 4,
                                bottom: 4,
                                child: Material(
                                  color: AppColors.surfaceOf(context),
                                  shape: const CircleBorder(),
                                  elevation: 2,
                                  child: InkWell(
                                    onTap: _showEditNameDialog,
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.borderOf(context),
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.edit_rounded,
                                        size: 16,
                                        color: AppColors.primaryOf(context),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textMutedOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoftOf(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      role,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryOf(context),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          // Compact Student Metrics Bar + Settings Sections
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(
                  () => Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              value: '${_homeController.enrolledCourses.length}',
                              label: 'Courses',
                              color: AppColors.primary,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: AppColors.border,
                          ),
                          Expanded(
                            child: _MetricTile(
                              value: '${_homeController.totalCompletedLessons}',
                              label: 'Lessons Done',
                              color: AppColors.secondary,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: AppColors.border,
                          ),
                          Expanded(
                            child: _MetricTile(
                              value: _syncService.pendingCount.value == 0
                                  ? 'Synced'
                                  : '${_syncService.pendingCount.value} Queued',
                              label: 'Offline Sync',
                              color: _syncService.pendingCount.value == 0
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'APPEARANCE',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Card(
                  child: Obx(
                    () => SwitchListTile(
                      secondary: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _themeController.isDarkMode
                              ? AppColors.darkSurfaceVariant
                              : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          _themeController.isDarkMode
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          size: 20,
                          color: _themeController.isDarkMode
                              ? AppColors.darkPrimary
                              : AppColors.primary,
                        ),
                      ),
                      title: const Text(
                        'Night Mode',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        _themeController.isDarkMode
                            ? 'Dark theme active for comfortable night study'
                            : 'Day theme active',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                      value: _themeController.isDarkMode,
                      onChanged: (_) => _themeController.toggleDayNight(),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'ACCOUNT & SECURITY',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      _ProfileMenuTile(
                        icon: Icons.receipt_long_rounded,
                        iconBg: AppColors.primarySoft,
                        iconColor: AppColors.primary,
                        title: 'My Orders & Purchases',
                        subtitle: 'View receipts or verify pending payments',
                        onTap: () => Get.toNamed(AppRoutes.orders),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.devices_rounded,
                        iconBg: AppColors.secondarySoft,
                        iconColor: AppColors.secondary,
                        title: 'Active Devices & Sessions',
                        subtitle: 'View or sign out logged-in devices',
                        onTap: () => Get.toNamed(AppRoutes.sessions),
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.lock_reset_rounded,
                        iconBg: AppColors.warningSoft,
                        iconColor: AppColors.warning,
                        title: 'Change Password',
                        subtitle: 'Update password & secure other devices',
                        onTap: _showChangePasswordDialog,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'SESSION',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      _ProfileMenuTile(
                        icon: Icons.logout_rounded,
                        iconBg: AppColors.errorSoft,
                        iconColor: AppColors.error,
                        title: 'Sign Out This Device',
                        titleColor: AppColors.error,
                        onTap: _profileController.logoutCurrentDevice,
                      ),
                      const Divider(),
                      _ProfileMenuTile(
                        icon: Icons.phonelink_erase_rounded,
                        iconBg: AppColors.errorSoft,
                        iconColor: AppColors.error,
                        title: 'Sign Out All Devices',
                        subtitle: 'Closes every active session',
                        titleColor: AppColors.error,
                        onTap: _profileController.logoutAllDevices,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final double size;
  final Color color;

  const _Dot({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.72),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _SegmentedAvatarRingPainter extends CustomPainter {
  final Color ringColor;
  final Color accentColor;

  _SegmentedAvatarRingPainter({
    required this.ringColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 3;

    // Subtle full background ring
    final basePaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    // Open arc mirroring the clean segmented frame in the reference
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, -math.pi * 0.78, math.pi * 1.48, false, basePaint);

    final accentPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, math.pi * 0.84, math.pi * 0.22, false, accentPaint);
  }

  @override
  bool shouldRepaint(covariant _SegmentedAvatarRingPainter oldDelegate) => false;
}

class _MetricTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _MetricTile({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: titleColor ?? AppColors.textPrimaryOf(context),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondaryOf(context),
              ),
            )
          : null,
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textMuted,
      ),
    );
  }
}
