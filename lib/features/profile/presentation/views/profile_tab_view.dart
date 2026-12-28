import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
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

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _profileController.refreshProfile,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Obx(() {
            final user = _authController.currentUser.value;
            final initials = (user?.name.isNotEmpty ?? false)
                ? user!.name.trim()[0].toUpperCase()
                : 'S';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Student',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? 'Signed in',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              (user?.role ?? 'student').toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _showEditNameDialog,
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Edit name',
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.receipt_long_rounded),
                  title: const Text('My Orders & Purchases'),
                  subtitle: const Text('View receipts or verify pending payments'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(AppRoutes.orders),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.devices_rounded),
                  title: const Text('Active Devices & Sessions'),
                  subtitle: const Text('View or sign out logged-in devices'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Get.toNamed(AppRoutes.sessions),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded),
                  title: const Text('Change Password'),
                  subtitle: const Text('Update password & secure other devices'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showChangePasswordDialog,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Sign Out This Device',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: _profileController.logoutCurrentDevice,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.phonelink_erase_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Sign Out All Devices',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Closes every active session'),
                  onTap: _profileController.logoutAllDevices,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
