import 'dart:convert';

import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/features/quizzes/data/models/quiz_model.dart';
import 'package:sqflite/sqflite.dart';

class QuizRepository {
  final ApiClient _apiClient;
  final AppDatabase _appDatabase;

  QuizRepository({
    required ApiClient apiClient,
    required AppDatabase appDatabase,
  }) : _apiClient = apiClient,
       _appDatabase = appDatabase;

  Future<List<QuizSummaryModel>> fetchCourseQuizzes(String courseId) async {
    final response = await _apiClient.get(ApiEndpoints.courseQuizzes(courseId));
    final raw = response.data as List<dynamic>? ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(QuizSummaryModel.fromJson)
        .toList();
  }

  Future<QuizAttemptModel> startOrResumeAttempt(String quizId) async {
    final response = await _apiClient.post(ApiEndpoints.quizAttempts(quizId));
    return QuizAttemptModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<QuizAttemptModel> getAttempt(String attemptId) async {
    final response = await _apiClient.get(ApiEndpoints.attemptById(attemptId));
    return QuizAttemptModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<QuizAttemptModel> saveAnswers({
    required String attemptId,
    required List<QuizAnswerModel> answers,
  }) async {
    final response = await _apiClient.put(
      ApiEndpoints.attemptAnswers(attemptId),
      body: {'answers': answers.map((a) => a.toJson()).toList()},
    );
    return QuizAttemptModel.fromJson(response.data as Map<String, dynamic>);
  }

  /// Submits answers; if server returns `ATTEMPT_CLOSED` (time ran out),
  /// automatically loads the auto-graded result via `GET /attempts/{id}`.
  Future<QuizAttemptModel> submitAttempt({
    required String attemptId,
    required List<QuizAnswerModel> answers,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiEndpoints.attemptSubmit(attemptId),
        body: {'answers': answers.map((a) => a.toJson()).toList()},
      );
      await clearDraft(attemptId);
      return QuizAttemptModel.fromJson(response.data as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.isAttemptClosed) {
        await clearDraft(attemptId);
        return getAttempt(attemptId);
      }
      rethrow;
    }
  }

  // --- Local Draft Persistence (`quiz_drafts`) ---

  Future<void> saveDraft({
    required String attemptId,
    required String quizId,
    required Map<String, List<int>> selectedMap,
    DateTime? expiresAt,
    required int clockOffsetMs,
  }) async {
    final db = await _appDatabase.database;
    await db.insert(
      'quiz_drafts',
      {
        'attempt_id': attemptId,
        'quiz_id': quizId,
        'answers_json': jsonEncode(selectedMap),
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'clock_offset_ms': clockOffsetMs,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, List<int>>> loadDraft(String attemptId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'quiz_drafts',
      where: 'attempt_id = ?',
      whereArgs: [attemptId],
      limit: 1,
    );
    if (rows.isEmpty) return {};
    try {
      final raw = rows.first['answers_json'] as String? ?? '{}';
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(
          key,
          (value as List<dynamic>).map((e) => (e as num).toInt()).toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> clearDraft(String attemptId) async {
    final db = await _appDatabase.database;
    await db.delete(
      'quiz_drafts',
      where: 'attempt_id = ?',
      whereArgs: [attemptId],
    );
  }
}
