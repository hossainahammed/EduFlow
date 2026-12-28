import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/constants/app_constants.dart';
import 'package:edu_flow/core/errors/error_mapper.dart';
import 'package:edu_flow/core/network/api_logger.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';

class ApiResponse {
  final int statusCode;
  final dynamic data;
  final Map<String, dynamic>? meta;
  final String? requestId;

  const ApiResponse({
    required this.statusCode,
    required this.data,
    this.meta,
    this.requestId,
  });
}

class ApiClient {
  final http.Client _httpClient;
  final TokenStore _tokenStore;
  final String baseUrl;
  final VoidCallback? onSessionExpired;

  Completer<bool>? _refreshCompleter;

  ApiClient({
    http.Client? httpClient,
    required TokenStore tokenStore,
    this.baseUrl = ApiEndpoints.baseUrl,
    this.onSessionExpired,
  }) : _httpClient = httpClient ?? http.Client(),
       _tokenStore = tokenStore;

  Uri buildUri(String path, [Map<String, dynamic>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) return uri;

    final cleanParams = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        cleanParams[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: cleanParams);
  }

  Future<ApiResponse> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
    bool retryOnFailure = true,
  }) {
    return _send(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
      retryOnFailure: retryOnFailure,
    );
  }

  Future<ApiResponse> post(
    String path, {
    Object? body,
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'POST',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
      retryOnFailure: false,
    );
  }

  Future<ApiResponse> put(
    String path, {
    Object? body,
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'PUT',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
      retryOnFailure: false,
    );
  }

  Future<ApiResponse> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'PATCH',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
      retryOnFailure: false,
    );
  }

  Future<ApiResponse> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = true,
  }) {
    return _send(
      method: 'DELETE',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
      retryOnFailure: false,
    );
  }

  Future<ApiResponse> _send({
    required String method,
    required String path,
    Object? body,
    Map<String, dynamic>? queryParameters,
    required bool requiresAuth,
    required bool retryOnFailure,
    bool hasRetriedAuth = false,
    int attempt = 1,
  }) async {
    StoredSession? session;
    if (requiresAuth) {
      session = await _tokenStore.readSession();
      if (session != null &&
          session.isExpiredOrNearExpiry(AppConstants.proactiveRefreshBuffer)) {
        final refreshed = await _refreshTokensSingleFlight();
        if (refreshed) {
          session = await _tokenStore.readSession();
        }
      }
    }

    final uri = buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (requiresAuth && session != null)
        'Authorization': 'Bearer ${session.accessToken}',
    };

    final encodedBody = body != null ? jsonEncode(body) : null;
    final sw = Stopwatch()..start();
    ApiLogger.logRequest(method: method, uri: uri, body: encodedBody);

    try {
      final response = await _executeRaw(
        method: method,
        uri: uri,
        headers: headers,
        body: encodedBody,
      ).timeout(AppConstants.requestTimeout);
      sw.stop();
      ApiLogger.logResponse(
        method: method,
        uri: uri,
        response: response,
        elapsedMs: sw.elapsedMilliseconds,
      );

      // Handle 401 with single-flight single-use refresh token rotation
      if (response.statusCode == 401 &&
          requiresAuth &&
          !hasRetriedAuth &&
          path != ApiEndpoints.refresh) {
        final refreshed = await _refreshTokensSingleFlight();
        if (refreshed) {
          return _send(
            method: method,
            path: path,
            body: body,
            queryParameters: queryParameters,
            requiresAuth: requiresAuth,
            retryOnFailure: retryOnFailure,
            hasRetriedAuth: true,
            attempt: attempt,
          );
        }
        onSessionExpired?.call();
        throw ErrorMapper.fromResponse(response);
      }

      // Respect 429 Retry-After when wait is short and safe
      if (response.statusCode == 429 && attempt < 2) {
        final mapped = ErrorMapper.fromResponse(response);
        final waitSec = mapped.retryAfterSeconds;
        if (waitSec != null && waitSec > 0 && waitSec <= 5) {
          await Future<void>.delayed(Duration(seconds: waitSec));
          return _send(
            method: method,
            path: path,
            body: body,
            queryParameters: queryParameters,
            requiresAuth: requiresAuth,
            retryOnFailure: retryOnFailure,
            hasRetriedAuth: hasRetriedAuth,
            attempt: attempt + 1,
          );
        }
        throw mapped;
      }

      // Transient 5xx retry for safe GET calls
      if (response.statusCode >= 500 &&
          retryOnFailure &&
          attempt < AppConstants.maxRetryAttempts) {
        await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
        return _send(
          method: method,
          path: path,
          body: body,
          queryParameters: queryParameters,
          requiresAuth: requiresAuth,
          retryOnFailure: retryOnFailure,
          hasRetriedAuth: hasRetriedAuth,
          attempt: attempt + 1,
        );
      }

      return _parseSuccessOrThrow(response);
    } catch (error) {
      sw.stop();
      ApiLogger.logError(
        method: method,
        uri: uri,
        error: error,
        elapsedMs: sw.elapsedMilliseconds,
      );
      final mapped = ErrorMapper.fromException(error);
      if (mapped.isNetworkError &&
          retryOnFailure &&
          attempt < AppConstants.maxRetryAttempts) {
        await Future<void>.delayed(Duration(milliseconds: 600 * attempt));
        return _send(
          method: method,
          path: path,
          body: body,
          queryParameters: queryParameters,
          requiresAuth: requiresAuth,
          retryOnFailure: retryOnFailure,
          hasRetriedAuth: hasRetriedAuth,
          attempt: attempt + 1,
        );
      }
      throw mapped;
    }
  }

  /// Ensures only ONE `/auth/refresh` request executes at a time across the
  /// entire app. Because refresh tokens are single-use, concurrent refresh
  /// calls would reuse an old token and terminate the student's session.
  Future<bool> _refreshTokensSingleFlight() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final current = await _tokenStore.readSession();
      if (current == null || current.refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }

      final uri = buildUri(ApiEndpoints.refresh);
      ApiLogger.logInfo('Refreshing single-use session tokens...');
      final sw = Stopwatch()..start();
      final response = await _httpClient
          .post(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'refreshToken': current.refreshToken}),
          )
          .timeout(AppConstants.requestTimeout);
      sw.stop();
      ApiLogger.logResponse(
        method: 'POST',
        uri: uri,
        response: response,
        elapsedMs: sw.elapsedMilliseconds,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>;
        final nextSession = StoredSession(
          accessToken: data['accessToken'] as String,
          refreshToken: data['refreshToken'] as String,
          accessTokenExpiresAt:
              DateTime.tryParse(data['accessTokenExpiresAt']?.toString() ?? '') ??
              DateTime.now().toUtc().add(const Duration(minutes: 15)),
          sessionId: data['sessionId']?.toString() ?? current.sessionId,
        );
        await _tokenStore.saveSession(nextSession);
        if (data['user'] is Map<String, dynamic>) {
          await _tokenStore.saveUserJson(data['user'] as Map<String, dynamic>);
        }
        completer.complete(true);
        return true;
      }

      // Only clear session if server explicitly rejected the refresh token
      if (response.statusCode == 401 || response.statusCode == 403) {
        await _tokenStore.clearAll();
      }
      completer.complete(false);
      return false;
    } catch (_) {
      // Do NOT clear session on transient offline errors!
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<http.Response> _executeRaw({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    String? body,
  }) {
    switch (method) {
      case 'GET':
        return _httpClient.get(uri, headers: headers);
      case 'POST':
        return _httpClient.post(uri, headers: headers, body: body);
      case 'PUT':
        return _httpClient.put(uri, headers: headers, body: body);
      case 'PATCH':
        return _httpClient.patch(uri, headers: headers, body: body);
      case 'DELETE':
        return _httpClient.delete(uri, headers: headers, body: body);
      default:
        throw UnsupportedError('Unsupported HTTP method: $method');
    }
  }

  ApiResponse _parseSuccessOrThrow(http.Response response) {
    final requestId =
        response.headers['x-request-id'] ?? response.headers['X-Request-Id'];

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ErrorMapper.fromResponse(response);
    }

    if (response.statusCode == 204 || response.body.trim().isEmpty) {
      return ApiResponse(
        statusCode: response.statusCode,
        data: null,
        requestId: requestId,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      if (decoded['success'] == false) {
        throw ErrorMapper.fromResponse(response);
      }
      return ApiResponse(
        statusCode: response.statusCode,
        data: decoded['data'],
        meta: decoded['meta'] is Map<String, dynamic>
            ? decoded['meta'] as Map<String, dynamic>
            : null,
        requestId: requestId,
      );
    }

    return ApiResponse(
      statusCode: response.statusCode,
      data: decoded,
      requestId: requestId,
    );
  }

  void dispose() {
    _httpClient.close();
  }
}
