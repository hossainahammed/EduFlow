import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/downloads/data/models/download_item_model.dart';
import 'package:edu_flow/features/downloads/presentation/controllers/download_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DownloadsTabView extends StatefulWidget {
  const DownloadsTabView({super.key});

  @override
  State<DownloadsTabView> createState() => _DownloadsTabViewState();
}

class _DownloadsTabViewState extends State<DownloadsTabView> {
  final _downloads = Get.find<DownloadController>();
  final _sync = Get.find<SyncService>();

  @override
  void initState() {
    super.initState();
    _downloads.refreshOutbox();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        await _downloads.loadDownloads();
        await _sync.syncAll();
        await _downloads.refreshOutbox();
      },
      child: Obx(() {
        final items = _downloads.downloads.values.toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        final outbox = _downloads.outboxItems;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Offline Sync Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.cloud_sync_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Offline Sync Queue',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _sync.pendingCount.value > 0
                                    ? '${_sync.pendingCount.value} update(s) waiting to sync'
                                    : 'All local progress & enrollments are synced',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: _sync.isSyncing.value
                              ? null
                              : () async {
                                  await _sync.syncAll();
                                  await _downloads.refreshOutbox();
                                },
                          child: Text(
                            _sync.isSyncing.value ? 'Syncing' : 'Sync Now',
                          ),
                        ),
                      ],
                    ),
                    if (outbox.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 8),
                      ...outbox.take(5).map((m) {
                        final isRejected = m.status == 'rejected';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(
                                isRejected
                                    ? Icons.error_outline_rounded
                                    : Icons.schedule_rounded,
                                size: 15,
                                color: isRejected
                                    ? AppColors.error
                                    : AppColors.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${m.type} (${m.status})${m.errorMessage != null ? ': ${m.errorMessage}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Downloaded Lessons (${items.length})',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: const BoxDecoration(
                          color: AppColors.secondarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.download_for_offline_outlined,
                          size: 34,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No offline downloads yet',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Open any video or audio lesson and tap "Download for Offline". Downloads support pause & resume over unstable networks.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _DownloadRowCard(
                    item: item,
                    onPlay: () => _downloads.openDownloadedLesson(item),
                    onPause: () => _downloads.pauseDownload(item.lessonId),
                    onResume: () => _downloads.resumeFromTab(item),
                    onDelete: () => _downloads.deleteDownload(item.lessonId),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _DownloadRowCard extends StatelessWidget {
  final DownloadItemModel item;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onDelete;

  const _DownloadRowCard({
    required this.item,
    required this.onPlay,
    required this.onPause,
    required this.onResume,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = item.isCompleted
        ? AppColors.success
        : (item.isFailed ? AppColors.error : AppColors.primary);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: item.isCompleted
                        ? AppColors.successSoft
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    item.isCompleted
                        ? Icons.offline_pin_rounded
                        : Icons.downloading_rounded,
                    color: statusColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item.status.toUpperCase()} • ${item.formattedProgress}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.textMuted,
                  ),
                  tooltip: 'Remove download',
                ),
              ],
            ),
            if (!item.isCompleted) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: item.progressRatio > 0 ? item.progressRatio : null,
                  minHeight: 6,
                  backgroundColor: AppColors.surfaceVariant,
                  color: item.isFailed ? AppColors.error : AppColors.primary,
                ),
              ),
            ],
            if (item.errorMessage != null && item.isFailed) ...[
              const SizedBox(height: 6),
              Text(
                item.errorMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (item.isCompleted)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onPlay,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Play Offline'),
                    ),
                  )
                else if (item.isDownloading)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onPause,
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: Text('Pause (${item.progressPercent}%)'),
                    ),
                  )
                else
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onResume,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(
                        item.downloadedBytes > 0
                            ? 'Resume (${item.progressPercent}%)'
                            : 'Start Download',
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
