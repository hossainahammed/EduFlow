import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/player/data/models/playback_model.dart';

class ProgressSaveResult {
  final bool syncedWithServer;
  final int positionSeconds;
  final bool completed;

  const ProgressSaveResult({
    required this.syncedWithServer,
    required this.positionSeconds,
    required this.completed,
  });
}

class PlayerRepository {
  final ApiClient _apiClient;
  final LearningDao _learningDao;
  final ConnectivityService _connectivity;
  final SyncService _syncService;

  PlayerRepository({
    required ApiClient apiClient,
    required LearningDao learningDao,
    required ConnectivityService connectivity,
    required SyncService syncService,
  }) : _apiClient = apiClient,
       _learningDao = learningDao,
       _connectivity = connectivity,
       _syncService = syncService;

  Future<PlaybackInfoModel> fetchPlaybackInfo(String lessonId) async {
    final response = await _apiClient.get(
      ApiEndpoints.lessonPlayback(lessonId),
      retryOnFailure: true,
    );
    return PlaybackInfoModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<LessonModel?> fetchLessonDetail(String lessonId) async {
    if (_connectivity.isOnline.value) {
      try {
        final response = await _apiClient.get(
          ApiEndpoints.lessonById(lessonId),
        );
        final lesson = LessonModel.fromJson(
          response.data as Map<String, dynamic>,
        );
        await _learningDao.upsertLessons([lesson]);
        return lesson;
      } on ApiException {
        // Fallback to cached lesson offline
      }
    }
    return _learningDao.getLessonById(lessonId);
  }

  Future<LessonProgressModel?> getLocalProgress(String lessonId) {
    return _learningDao.getLessonProgress(lessonId);
  }

  /// Local-first progress persistence:
  /// 1. Always saves immediately to SQLite + queues `progress.upsert` in outbox.
  /// 2. If online, pushes directly via `PUT /lessons/{id}/progress` and clears
  ///    the pending outbox mutation on success.
  /// 3. If offline or interrupted, leaves it safely queued for `/sync/push`.
  Future<ProgressSaveResult> saveProgress({
    required String lessonId,
    required String courseId,
    required int positionSeconds,
    required bool completed,
  }) async {
    final safePos = positionSeconds < 0 ? 0 : positionSeconds;

    // 1. Always persist locally first so progress is never lost
    await _syncService.enqueueProgress(
      lessonId: lessonId,
      courseId: courseId,
      positionSeconds: safePos,
      completed: completed,
    );

    if (!_connectivity.isOnline.value) {
      return ProgressSaveResult(
        syncedWithServer: false,
        positionSeconds: safePos,
        completed: completed,
      );
    }

    try {
      final response = await _apiClient.put(
        ApiEndpoints.lessonProgress(lessonId),
        body: {
          'positionSeconds': safePos,
          'completed': completed,
        },
      );
      if (response.data is Map<String, dynamic>) {
        final serverProgress = LessonProgressModel.fromJson(
          response.data as Map<String, dynamic>,
          courseId: courseId,
        );
        await _learningDao.upsertProgress(serverProgress);
      }
      // Remove any pending outbox items for this lesson since server is now up to date
      final pending = await _learningDao.getPendingMutations();
      for (final m in pending) {
        if (m.type == 'progress.upsert' && m.entityId == lessonId) {
          await _learningDao.deleteOutboxMutation(m.mutationId);
        }
      }
      await _syncService.refreshPendingCount();
      _syncService.syncVersion.value++;
      return ProgressSaveResult(
        syncedWithServer: true,
        positionSeconds: safePos,
        completed: completed,
      );
    } on ApiException {
      // Keep safely queued in sync_outbox for automatic /sync/push on recovery
      return ProgressSaveResult(
        syncedWithServer: false,
        positionSeconds: safePos,
        completed: completed,
      );
    }
  }
}
