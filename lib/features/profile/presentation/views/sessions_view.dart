import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/features/profile/presentation/controllers/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class SessionsView extends StatefulWidget {
  const SessionsView({super.key});

  @override
  State<SessionsView> createState() => _SessionsViewState();
}

class _SessionsViewState extends State<SessionsView> {
  final _controller = Get.find<ProfileController>();

  @override
  void initState() {
    super.initState();
    _controller.loadSessions();
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('MMM d, h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Active Devices'),
        actions: [
          TextButton(
            onPressed: _controller.logoutAllDevices,
            child: const Text(
              'Sign out all',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: Obx(() {
              if (_controller.isLoadingSessions.value &&
                  _controller.sessions.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              final err = _controller.sessionsError.value;
              if (err != null && _controller.sessions.isEmpty) {
                return ErrorStateView.fromException(
                  err,
                  onRetry: _controller.loadSessions,
                );
              }
              return RefreshIndicator(
                onRefresh: _controller.loadSessions,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _controller.sessions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final session = _controller.sessions[index];
                    return Card(
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: session.isCurrent
                                ? AppColors.successSoft
                                : AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.smartphone_rounded,
                            color: session.isCurrent
                                ? AppColors.success
                                : AppColors.textSecondary,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                session.deviceName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (session.isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.successSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'This device',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          'Last active: ${formatter.format(session.lastUsedAt.toLocal())}',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.logout_rounded,
                            color: AppColors.error,
                          ),
                          tooltip: 'Revoke session',
                          onPressed: () => _controller.revokeSession(session),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
