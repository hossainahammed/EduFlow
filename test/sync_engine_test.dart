import 'dart:convert';

import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeTokenStore implements TokenStore {
  @override
  Future<void> clearAll() async {}

  @override
  Future<StoredSession?> readSession() async => StoredSession(
    accessToken: 'valid_token',
    refreshToken: 'refresh_token',
    accessTokenExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    sessionId: 'sess-1',
  );

  @override
  Future<Map<String, dynamic>?> readUserJson() async => null;

  @override
  Future<void> saveSession(StoredSession session) async {}

  @override
  Future<void> saveUserJson(Map<String, dynamic> userJson) async {}
}

class _AlwaysOnlineConnectivity extends ConnectivityService {
  _AlwaysOnlineConnectivity() {
    isOnline.value = true;
  }
}

void main() {
  sqfliteFfiInit();

  late Database rawDb;
  late AppDatabase appDb;
  late LearningDao dao;

  setUp(() async {
    rawDb = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: AppDatabase.createSchema,
      ),
    );
    appDb = AppDatabase(testDatabase: rawDb);
    dao = LearningDao(appDatabase: appDb);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('GET /sync/pull loops cursors until hasMore is false and caches courses/lessons', () async {
    var pullCalls = 0;
    final mockHttp = MockClient((request) async {
      pullCalls++;
      final cursor = request.url.queryParameters['cursor'];
      if (cursor == null) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'changes': [
                {
                  'entity': 'course',
                  'id': 'c-1',
                  'op': 'upsert',
                  'record': {
                    'id': 'c-1',
                    'title': 'Offline-First Apps',
                    'description': 'Resilient Flutter',
                    'category': 'Mobile',
                    'level': 'advanced',
                    'status': 'published',
                    'thumbnailUrl': null,
                    'instructorId': 'inst-1',
                    'instructorName': 'Imran Instructor',
                    'lessonCount': 1,
                    'studentCount': 3,
                    'isEnrolled': false,
                    'isBookmarked': false,
                    'price': 500,
                    'ratingAverage': null,
                    'ratingCount': 0,
                    'rev': 1,
                    'createdAt': '2026-12-27T14:26:45.481Z',
                    'updatedAt': '2026-12-27T17:26:45.491Z',
                  },
                },
              ],
              'cursor': 'cursor_page_2',
              'hasMore': true,
            },
          }),
          200,
        );
      }

      expect(cursor, 'cursor_page_2');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'changes': [
              {
                'entity': 'lesson',
                'id': 'l-1',
                'op': 'upsert',
                'record': {
                  'id': 'l-1',
                  'courseId': 'c-1',
                  'title': 'Introduction',
                  'type': 'video',
                  'content': null,
                  'mediaId': 'm-1',
                  'durationSeconds': 120,
                  'position': 1,
                  'isPreview': true,
                  'isLocked': false,
                  'rev': 2,
                  'createdAt': '2026-12-27T14:26:45.481Z',
                  'updatedAt': '2026-12-27T17:26:45.491Z',
                },
              },
            ],
            'cursor': 'cursor_final',
            'hasMore': false,
          },
        }),
        200,
      );
    });

    final sync = SyncService(
      apiClient: ApiClient(httpClient: mockHttp, tokenStore: _FakeTokenStore()),
      appDatabase: appDb,
      learningDao: dao,
      connectivity: _AlwaysOnlineConnectivity(),
    );

    final applied = await sync.pullChanges();
    expect(pullCalls, 2);
    expect(applied, 2);
    expect(await appDb.getMeta('pull_cursor'), 'cursor_final');

    final course = await dao.getCourseById('c-1');
    final lessons = await dao.getLessonsForCourse('c-1');
    expect(course?.title, 'Offline-First Apps');
    expect(lessons.length, 1);
    expect(lessons.first.title, 'Introduction');
  });

  test('POST /sync/push handles applied, conflict merge, and rejected rollback', () async {
    // Seed 2 queued mutations: progress conflict + rejected enrollment
    await dao.upsertEnrollment(
      id: 'local_c_paid',
      courseId: 'c_paid',
      rev: 0,
      createdAt: '2026-12-28T00:00:00Z',
      updatedAt: '2026-12-28T00:00:00Z',
    );
    await dao.enqueueMutation(
      mutationId: 'm-progress',
      type: 'progress.upsert',
      entityId: 'l-1',
      payload: {
        'lessonId': 'l-1',
        'positionSeconds': 95,
        'completed': false,
        'clientUpdatedAt': '2026-12-28T10:00:00Z',
      },
    );
    await dao.enqueueMutation(
      mutationId: 'm-enroll-paid',
      type: 'enrollment.upsert',
      entityId: 'c_paid',
      payload: {'courseId': 'c_paid'},
    );

    final mockHttp = MockClient((request) async {
      expect(request.url.path.endsWith('/sync/push'), isTrue);
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'results': [
              {
                'mutationId': 'm-progress',
                'status': 'conflict',
                'record': {
                  'id': 'p-srv-1',
                  'lessonId': 'l-1',
                  'positionSeconds': 40,
                  'status': 'in_progress',
                  'rev': 7,
                  'clientUpdatedAt': '2026-12-28T09:00:00Z',
                  'updatedAt': '2026-12-28T09:00:00Z',
                },
              },
              {
                'mutationId': 'm-enroll-paid',
                'status': 'rejected',
                'error': {
                  'code': 'PAYMENT_REQUIRED',
                  'message': 'Paid course requires checkout',
                },
              },
            ],
          },
        }),
        200,
      );
    });

    final sync = SyncService(
      apiClient: ApiClient(httpClient: mockHttp, tokenStore: _FakeTokenStore()),
      appDatabase: appDb,
      learningDao: dao,
      connectivity: _AlwaysOnlineConnectivity(),
    );

    final summary = await sync.pushPendingMutations();
    expect(summary.conflictsResolved, 1);
    expect(summary.rejected, 1);

    // Conflict resolution re-queued merged position 95 with baseRev = 7!
    final pendingAfter = await dao.getPendingMutations();
    expect(pendingAfter.length, 1);
    expect(pendingAfter.first.baseRev, 7);
    expect(pendingAfter.first.payload['positionSeconds'], 95);

    // Rejected enrollment rolled back locally
    final enrolled = await dao.getEnrolledCourses();
    expect(enrolled.any((e) => e.course.id == 'c_paid'), isFalse);
  });
}
