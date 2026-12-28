import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiLogger {
  ApiLogger._();

  static const String _reset = '\x1B[0m';
  static const String _green = '\x1B[32m';
  static const String _red = '\x1B[31m';
  static const String _yellow = '\x1B[33m';
  static const String _cyan = '\x1B[36m';

  static void logRequest({
    required String method,
    required Uri uri,
    String? body,
  }) {
    if (!kDebugMode) return;
    debugPrint('$_cyan━━━▶ [$method] $uri$_reset');
    if (body != null && body.isNotEmpty) {
      debugPrint('$_cyan     Body: ${_prettyJson(_redactSensitive(body))}$_reset');
    }
  }

  static void logResponse({
    required String method,
    required Uri uri,
    required http.Response response,
    required int elapsedMs,
  }) {
    if (!kDebugMode) return;
    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
    final color = isSuccess ? _green : _red;
    final symbol = isSuccess ? '✔' : '✖';
    final requestId =
        response.headers['x-request-id'] ?? response.headers['X-Request-Id'];

    debugPrint(
      '$color◀━━━ $symbol [${response.statusCode}] $method $uri (${elapsedMs}ms)'
      '${requestId != null ? ' | reqId: $requestId' : ''}$_reset',
    );
    if (response.body.trim().isNotEmpty) {
      final formatted = _prettyJson(response.body);
      final clipped = formatted.length > 1800
          ? '${formatted.substring(0, 1800)}\n... (truncated ${formatted.length - 1800} chars)'
          : formatted;
      debugPrint('$color$clipped$_reset');
    }
  }

  static void logError({
    required String method,
    required Uri uri,
    required Object error,
    required int elapsedMs,
  }) {
    if (!kDebugMode) return;
    debugPrint('$_red◀━━━ ✖ [ERROR] $method $uri (${elapsedMs}ms) → $error$_reset');
  }

  static void logInfo(String message) {
    if (!kDebugMode) return;
    debugPrint('$_yellow⚡ [API] $message$_reset');
  }

  static String _prettyJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return raw;
    }
  }

  static String _redactSensitive(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final copy = Map<String, dynamic>.from(decoded);
        for (final key in ['password', 'currentPassword', 'newPassword']) {
          if (copy.containsKey(key)) {
            copy[key] = '***';
          }
        }
        return jsonEncode(copy);
      }
    } catch (_) {
      // Ignore non-JSON bodies
    }
    return raw;
  }
}
