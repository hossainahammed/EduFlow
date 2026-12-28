import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';

class OfflineBanner extends StatelessWidget {
  final int pendingCount;
  final VoidCallback? onTapPending;

  const OfflineBanner({
    super.key,
    this.pendingCount = 0,
    this.onTapPending,
  });

  @override
  Widget build(BuildContext context) {
    final connectivity = Get.find<ConnectivityService>();

    return Obx(() {
      if (connectivity.isOnline.value) {
        return const SizedBox.shrink();
      }
      return Material(
        color: AppColors.offlineBg,
        child: InkWell(
          onTap: onTapPending,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 16,
                  color: AppColors.offline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    pendingCount > 0
                        ? 'Offline mode • $pendingCount update${pendingCount == 1 ? '' : 's'} queued safely'
                        : 'Offline mode • Studying from saved library',
                    style: const TextStyle(
                      color: AppColors.offline,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
