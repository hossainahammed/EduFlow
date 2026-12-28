import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/player/data/models/playback_model.dart';

class PlayerRepository {
  final ApiClient _apiClient;
  final LearningDao _learningDao;
  final ConnectivityService _connectivity;

  PlayerRepository({
    required ApiClient apiClient,
    required LearningDao learningDao,
    required ConnectivityService connectivity,
  }) : _apiClient = apiClient,
       _learningDao = learningDao,
       _connectivity = connectivity;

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
}
