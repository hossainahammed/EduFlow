import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:edu_flow/core/errors/api_exception.dart';

class ErrorMapper {
  ErrorMapper._();

  static ApiException fromResponse(http.Response response) {
    final headerRequestId =
        response.headers['x-request-id'] ?? response.headers['X-Request-Id'];
    final retryAfterRaw =
        response.headers['retry-after'] ?? response.headers['Retry-After'];
    final retryAfter = retryAfterRaw != null
        ? int.tryParse(retryAfterRaw.trim())
        : null;

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic>) {
          final rawDetails = err['details'];
          final details = rawDetails is List
              ? rawDetails
                    .whereType<Map<String, dynamic>>()
                    .map(FieldValidationError.fromJson)
                    .toList()
              : <FieldValidationError>[];

          final code = err['code']?.toString() ?? 'HTTP_${response.statusCode}';
          final rawMessage =
              err['message']?.toString() ?? _fallbackMessage(response.statusCode);
          final requestId = err['requestId']?.toString() ?? headerRequestId;

          return ApiException(
            statusCode: response.statusCode,
            code: code,
            message: friendlyMessage(code, rawMessage, retryAfter),
            details: details,
            requestId: requestId,
            retryAfterSeconds: retryAfter,
          );
        }
      }
    } catch (_) {
      // Non-JSON error body
    }

    return ApiException(
      statusCode: response.statusCode,
      code: 'HTTP_${response.statusCode}',
      message: _fallbackMessage(response.statusCode),
      requestId: headerRequestId,
      retryAfterSeconds: retryAfter,
    );
  }

  static ApiException fromException(Object error) {
    if (error is ApiException) return error;
    if (error is SocketException) {
      return const ApiException(
        code: 'NO_INTERNET',
        message: 'No internet connection. Your progress is safe offline.',
        isNetworkError: true,
      );
    }
    if (error is TimeoutException) {
      return const ApiException(
        statusCode: 408,
        code: 'REQUEST_TIMEOUT',
        message:
            'The connection is slow and timed out. Please try again when signal improves.',
        isNetworkError: true,
      );
    }
    if (error is http.ClientException) {
      return const ApiException(
        code: 'NETWORK_INTERRUPTED',
        message: 'Connection was interrupted. Tap Retry to continue.',
        isNetworkError: true,
      );
    }
    return ApiException(
      code: 'UNEXPECTED_ERROR',
      message: 'Something went wrong. Please try again.',
    );
  }

  static String friendlyMessage(
    String code,
    String serverMessage,
    int? retryAfterSeconds,
  ) {
    switch (code) {
      case 'EMAIL_TAKEN':
        return 'This email is already registered. Try logging in instead.';
      case 'RATE_LIMITED':
        if (retryAfterSeconds != null && retryAfterSeconds > 0) {
          return 'Too many requests. Please wait $retryAfterSeconds seconds and try again.';
        }
        return 'Too many requests. Please wait a moment and try again.';
      case 'CODE_INVALID':
        return 'The reset code is invalid or expired. Please request a new code.';
      case 'MEDIA_URL_EXPIRED':
        return 'Refreshing your video stream...';
      case 'ATTEMPT_CLOSED':
        return 'This exam attempt has ended. Loading your result...';
      case 'VALIDATION_ERROR':
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'Please check the highlighted fields.';
      default:
        return serverMessage.isNotEmpty
            ? serverMessage
            : 'Unable to complete the request right now.';
    }
  }

  static String _fallbackMessage(int statusCode) {
    switch (statusCode) {
      case 401:
        return 'Your session expired. Please sign in again.';
      case 403:
        return 'You do not have access to this content.';
      case 404:
        return 'The requested learning item could not be found.';
      case 429:
        return 'Too many requests right now. Please wait a moment.';
      default:
        if (statusCode >= 500) {
          return 'Our servers are temporarily busy. Your saved data is safe—please retry.';
        }
        return 'Request could not be completed (HTTP $statusCode).';
    }
  }
}
