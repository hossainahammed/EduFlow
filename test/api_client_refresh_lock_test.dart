import 'dart:convert';

import 'package:edu_flow/core/errors/error_mapper.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class InMemoryTokenStore implements TokenStore {
  StoredSession? _session;
  Map<String, dynamic>? _user;

  InMemoryTokenStore(this._session);

  @override
  Future<void> clearAll() async {
    _session = null;
    _user = null;
  }

  @override
  Future<StoredSession?> readSession() async => _session;

  @override
  Future<Map<String, dynamic>?> readUserJson() async => _user;

  @override
  Future<void> saveSession(StoredSession session) async {
    _session = session;
  }

  @override
  Future<void> saveUserJson(Map<String, dynamic> userJson) async {
    _user = userJson;
  }
}

void main() {
  group('ApiClient single-flight token refresh lock', () {
    test(
      'executes only ONE /auth/refresh call when 3 concurrent requests get 401',
      () async {
        var refreshCalls = 0;
        final tokenStore = InMemoryTokenStore(
          StoredSession(
            accessToken: 'expired_access_token',
            refreshToken: 'single_use_refresh_1',
            accessTokenExpiresAt: DateTime.now().toUtc().add(
              const Duration(minutes: 10),
            ),
            sessionId: 'sess-1',
          ),
        );

        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh')) {
            refreshCalls++;
            await Future<void>.delayed(const Duration(milliseconds: 60));
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['refreshToken'], 'single_use_refresh_1');

            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'fresh_access_token',
                  'refreshToken': 'single_use_refresh_2',
                  'accessTokenExpiresAt': DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 15))
                      .toIso8601String(),
                  'sessionId': 'sess-1',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }

          final authHeader = request.headers['Authorization'];
          if (authHeader == 'Bearer expired_access_token') {
            return http.Response(
              jsonEncode({
                'success': false,
                'error': {
                  'code': 'TOKEN_EXPIRED',
                  'message': 'Access token expired',
                  'requestId': 'req-401',
                },
              }),
              401,
              headers: {'content-type': 'application/json'},
            );
          }

          expect(authHeader, 'Bearer fresh_access_token');
          return http.Response(
            jsonEncode({'success': true, 'data': {'ok': true}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final client = ApiClient(
          httpClient: mockHttp,
          tokenStore: tokenStore,
        );

        final results = await Future.wait([
          client.get('/me'),
          client.get('/courses'),
          client.get('/me/courses'),
        ]);

        expect(refreshCalls, 1);
        expect(results.length, 3);
        expect((await tokenStore.readSession())?.refreshToken, 'single_use_refresh_2');
      },
    );
  });

  group('ErrorMapper', () {
    test('parses 429 RATE_LIMITED with Retry-After and X-Request-Id', () {
      final response = http.Response(
        jsonEncode({
          'success': false,
          'error': {
            'code': 'RATE_LIMITED',
            'message': 'Slow down',
            'requestId': 'req-abc-123',
          },
        }),
        429,
        headers: {
          'retry-after': '45',
          'x-request-id': 'req-abc-123',
        },
      );

      final ex = ErrorMapper.fromResponse(response);
      expect(ex.isRateLimited, isTrue);
      expect(ex.retryAfterSeconds, 45);
      expect(ex.requestId, 'req-abc-123');
      expect(ex.message, contains('45 seconds'));
    });

    test('parses ATTEMPT_CLOSED code cleanly', () {
      final response = http.Response(
        jsonEncode({
          'success': false,
          'error': {
            'code': 'ATTEMPT_CLOSED',
            'message': 'Attempt already closed',
            'requestId': 'req-quiz-1',
          },
        }),
        409,
      );

      final ex = ErrorMapper.fromResponse(response);
      expect(ex.isAttemptClosed, isTrue);
      expect(ex.requestId, 'req-quiz-1');
    });
  });
}
