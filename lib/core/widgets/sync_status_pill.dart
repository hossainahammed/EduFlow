import 'package:flutter/material.dart';
import 'package:edu_flow/app/theme/app_colors.dart';

class SyncStatusPill extends StatelessWidget {
  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final VoidCallback? onTap;

  const SyncStatusPill({
    super.key,
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final IconData icon;
    final String label;

    if (isSyncing) {
      bg = AppColors.primarySoft;
      fg = AppColors.primary;
      icon = Icons.sync_rounded;
      label = 'Syncing...';
    } else if (!isOnline) {
      bg = AppColors.offlineBg;
      fg = AppColors.offline;
      icon = Icons.cloud_off_rounded;
      label = pendingCount > 0 ? 'Offline ($pendingCount)' : 'Offline';
    } else if (pendingCount > 0) {
      bg = AppColors.warningSoft;
      fg = AppColors.warning;
      icon = Icons.cloud_upload_outlined;
      label = '$pendingCount pending';
    } else {
      bg = AppColors.successSoft;
      fg = AppColors.success;
      icon = Icons.cloud_done_outlined;
      label = 'Synced';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSyncing)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fg,
                ),
              )
            else
              Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
