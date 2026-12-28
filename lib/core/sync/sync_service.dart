import 'dart:async';

import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/constants/app_constants.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

class SyncPushSummary {
  final int applied;
  final int conflictsResolved;
  final int rejected;

  const SyncPushSummary({
    this.applied = 0,
    this.conflictsResolved = 0,
    this.rejected = 0,
  });
}

class SyncService extends GetxService {
  static const _kPullCursorKey = 'pull_cursor';
  static const _kLastSyncedKey = 'last_synced_at';

  final ApiClient _apiClient;
  final AppDatabase _appDatabase;
  final LearningDao _learningDao;
  final ConnectivityService _connectivity;
  final Uuid _uuid;

  SyncService({
    required ApiClient apiClient,
    required AppDatabase appDatabase,
    required LearningDao learningDao,
    required ConnectivityService connectivity,
    Uuid? uuid,
  }) : _apiClient = apiClient,
       _appDatabase = appDatabase,
       _learningDao = learningDao,
       _connectivity = connectivity,
       _uuid = uuid ?? const Uuid();

  final RxBool isSyncing = false.obs;
  final RxInt pendingCount = 0.obs;
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();
  final Rxn<String> lastSyncError = Rxn<String>();
  final RxInt syncVersion = 0.obs;

  StreamSubscription<void>? _reconnectSub;

  Future<void> initialize() async {
    pendingCount.value = await _learningDao.getPendingMutationCount();
    final savedLast = await _appDatabase.getMeta(_kLastSyncedKey);
    if (savedLast != null) {
      lastSyncedAt.value = DateTime.tryParse(savedLast);
    }
    _reconnectSub ??= _connectivity.onReconnected.listen((_) {
      syncAll();
    });
  }

  Future<void> refreshPendingCount() async {
    pendingCount.value = await _learningDao.getPendingMutationCount();
  }

  Future<void> enqueueEnrollment(String courseId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _learningDao.upsertEnrollment(
      id: 'local_$courseId',
      courseId: courseId,
      rev: 0,
      createdAt: now,
      updatedAt: now,
    );
    await _learningDao.enqueueMutation(
      mutationId: _uuid.v4(),
      type: 'enrollment.upsert',
      entityId: courseId,
      payload: {'courseId': courseId},
    );
    await refreshPendingCount();
    syncVersion.value++;

    if (_connectivity.isOnline.value) {
      unawaited(syncAll());
    }
  }

  Future<void> enqueueProgress({
    required String lessonId,
    required String courseId,
    required int positionSeconds,
    required bool completed,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = await _learningDao.getLessonProgress(lessonId);
    final nextStatus = (completed || (existing?.isCompleted ?? false))
        ? 'completed'
        : 'in_progress';
    final safePosition = positionSeconds < 0 ? 0 : positionSeconds;

    await _learningDao.upsertProgress(
      LessonProgressModel(
        lessonId: lessonId,
        courseId: courseId,
        serverId: existing?.serverId,
        positionSeconds: safePosition,
        status: nextStatus,
        rev: existing?.rev ?? 0,
        clientUpdatedAt: now,
        updatedAt: now,
        isDirty: true,
      ),
    );

    await _learningDao.enqueueMutation(
      mutationId: _uuid.v4(),
      type: 'progress.upsert',
      entityId: lessonId,
      baseRev: existing != null && existing.rev > 0 ? existing.rev : null,
      payload: {
        'lessonId': lessonId,
        'positionSeconds': safePosition,
        'completed': nextStatus == 'completed',
        'clientUpdatedAt': now.toIso8601String(),
      },
    );
    await refreshPendingCount();
    syncVersion.value++;
  }

  Future<void> syncAll({bool resetCursor = false}) async {
    if (!_connectivity.isOnline.value || isSyncing.value) return;
    isSyncing.value = true;
    lastSyncError.value = null;
    try {
      await _pushPendingInternal();
      await _pullChangesInternal(resetCursor: resetCursor);
      final now = DateTime.now().toUtc();
      await _appDatabase.setMeta(_kLastSyncedKey, now.toIso8601String());
      lastSyncedAt.value = now;
      syncVersion.value++;
    } on ApiException catch (e) {
      lastSyncError.value = e.message;
    } finally {
      await refreshPendingCount();
      isSyncing.value = false;
    }
  }

  Future<SyncPushSummary> pushPendingMutations() async {
    if (!_connectivity.isOnline.value) return const SyncPushSummary();
    try {
      final summary = await _pushPendingInternal();
      await refreshPendingCount();
      syncVersion.value++;
      return summary;
    } on ApiException catch (e) {
      lastSyncError.value = e.message;
      return const SyncPushSummary();
    }
  }

  Future<int> pullChanges({bool resetCursor = false}) async {
    if (!_connectivity.isOnline.value) return 0;
    if (isSyncing.value) return 0;
    isSyncing.value = true;
    lastSyncError.value = null;
    try {
      final count = await _pullChangesInternal(resetCursor: resetCursor);
      final now = DateTime.now().toUtc();
      await _appDatabase.setMeta(_kLastSyncedKey, now.toIso8601String());
      lastSyncedAt.value = now;
      syncVersion.value++;
      return count;
    } on ApiException catch (e) {
      lastSyncError.value = e.message;
      return 0;
    } finally {
      isSyncing.value = false;
    }
  }

  Future<SyncPushSummary> _pushPendingInternal() async {
    final pending = await _learningDao.getPendingMutations();
    if (pending.isEmpty) return const SyncPushSummary();

    final bodyMutations = pending.map((m) {
      return <String, dynamic>{
        'mutationId': m.mutationId,
        'type': m.type,
        'data': m.payload,
        if (m.baseRev != null) 'baseRev': m.baseRev,
      };
    }).toList();

    final response = await _apiClient.post(
      ApiEndpoints.syncPush,
      body: {'mutations': bodyMutations},
    );

    final data = response.data as Map<String, dynamic>? ?? {};
    final results = (data['results'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final byId = {for (final m in pending) m.mutationId: m};
    var applied = 0;
    var conflicts = 0;
    var rejected = 0;

    for (final res in results) {
      final mutationId = res['mutationId']?.toString() ?? '';
      final status = res['status']?.toString() ?? '';
      final record = res['record'] is Map<String, dynamic>
          ? res['record'] as Map<String, dynamic>
          : null;
      final error = res['error'] is Map<String, dynamic>
          ? res['error'] as Map<String, dynamic>
          : null;
      final item = byId[mutationId];
      if (item == null) continue;

      if (status == 'applied') {
        applied++;
        await _learningDao.deleteOutboxMutation(mutationId);
        if (record != null) {
          await _applyAuthoritativeRecord(item.type, record);
        }
      } else if (status == 'conflict') {
        conflicts++;
        await _learningDao.deleteOutboxMutation(mutationId);
        if (record != null) {
          await _resolveConflict(item, record);
        }
      } else if (status == 'rejected') {
        rejected++;
        final msg = error?['message']?.toString() ?? 'Rejected by server';
        await _learningDao.markOutboxRejected(mutationId, msg);
        await _rollbackRejected(item);
      }
    }

    return SyncPushSummary(
      applied: applied,
      conflictsResolved: conflicts,
      rejected: rejected,
    );
  }

  Future<void> _applyAuthoritativeRecord(
    String type,
    Map<String, dynamic> record,
  ) async {
    if (type == 'enrollment.upsert') {
      final now = DateTime.now().toUtc().toIso8601String();
      await _learningDao.upsertEnrollment(
        id: record['id']?.toString() ?? record['courseId']?.toString() ?? '',
        courseId: record['courseId']?.toString() ?? '',
        rev: (record['rev'] as num?)?.toInt() ?? 0,
        createdAt: record['createdAt']?.toString() ?? now,
        updatedAt: record['updatedAt']?.toString() ?? now,
      );
    } else if (type == 'progress.upsert') {
      final progress = LessonProgressModel.fromJson(record);
      await _learningDao.upsertProgress(progress);
    }
  }

  Future<void> _resolveConflict(
    SyncMutationItem item,
    Map<String, dynamic> serverRecord,
  ) async {
    if (item.type == 'progress.upsert') {
      final serverProgress = LessonProgressModel.fromJson(serverRecord);
      final localPos = (item.payload['positionSeconds'] as num?)?.toInt() ?? 0;
      final localDone = item.payload['completed'] == true;
      final mergedPos = localPos > serverProgress.positionSeconds
          ? localPos
          : serverProgress.positionSeconds;
      final mergedDone = localDone || serverProgress.isCompleted;

      // Store server authoritative state first
      await _learningDao.upsertProgress(serverProgress);

      // If local had further progress or completion, re-queue with baseRev = server.rev
      if (mergedPos > serverProgress.positionSeconds ||
          (mergedDone && !serverProgress.isCompleted)) {
        await _learningDao.enqueueMutation(
          mutationId: _uuid.v4(),
          type: 'progress.upsert',
          entityId: item.entityId,
          baseRev: serverProgress.rev,
          payload: {
            'lessonId': item.entityId,
            'positionSeconds': mergedPos,
            'completed': mergedDone,
            'clientUpdatedAt': DateTime.now().toUtc().toIso8601String(),
          },
        );
      }
      return;
    }

    await _applyAuthoritativeRecord(item.type, serverRecord);
  }

  Future<void> _rollbackRejected(SyncMutationItem item) async {
    if (item.type == 'enrollment.upsert') {
      await _learningDao.removeEnrollment(item.entityId);
    } else if (item.type == 'progress.upsert') {
      final existing = await _learningDao.getLessonProgress(item.entityId);
      if (existing != null) {
        await _learningDao.upsertProgress(
          LessonProgressModel(
            lessonId: existing.lessonId,
            courseId: existing.courseId,
            serverId: existing.serverId,
            positionSeconds: existing.positionSeconds,
            status: existing.status,
            rev: existing.rev,
            clientUpdatedAt: existing.clientUpdatedAt,
            updatedAt: existing.updatedAt,
            isDirty: false,
          ),
        );
      }
    }
  }

  Future<int> _pullChangesInternal({bool resetCursor = false}) async {
    String? cursor = resetCursor
        ? null
        : await _appDatabase.getMeta(_kPullCursorKey);
    var hasMore = true;
    var totalApplied = 0;

    while (hasMore) {
      final response = await _apiClient.get(
        ApiEndpoints.syncPull,
        queryParameters: {
          if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
          'limit': AppConstants.syncPullLimit,
        },
      );

      final data = response.data as Map<String, dynamic>? ?? {};
      final rawChanges = data['changes'] as List<dynamic>? ?? [];
      final changes = rawChanges.whereType<Map<String, dynamic>>().toList();

      if (changes.isNotEmpty) {
        await _learningDao.applySyncChanges(changes);
        totalApplied += changes.length;
      }

      final nextCursor = data['cursor']?.toString();
      if (nextCursor != null && nextCursor.isNotEmpty) {
        cursor = nextCursor;
        await _appDatabase.setMeta(_kPullCursorKey, nextCursor);
      }

      hasMore = data['hasMore'] == true;
      if (changes.isEmpty && hasMore) break;
    }
    return totalApplied;
  }

  @override
  void onClose() {
    _reconnectSub?.cancel();
    super.onClose();
  }
}
