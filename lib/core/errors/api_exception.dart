class FieldValidationError {
  final String field;
  final String message;

  const FieldValidationError({required this.field, required this.message});

  factory FieldValidationError.fromJson(Map<String, dynamic> json) {
    return FieldValidationError(
      field: json['field']?.toString() ?? '',
      message: json['message']?.toString() ?? 'Invalid value',
    );
  }
}

class ApiException implements Exception {
  final int? statusCode;
  final String code;
  final String message;
  final List<FieldValidationError> details;
  final String? requestId;
  final int? retryAfterSeconds;
  final bool isNetworkError;

  const ApiException({
    this.statusCode,
    required this.code,
    required this.message,
    this.details = const [],
    this.requestId,
    this.retryAfterSeconds,
    this.isNetworkError = false,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isRateLimited => statusCode == 429 || code == 'RATE_LIMITED';
  bool get isMediaExpired => code == 'MEDIA_URL_EXPIRED';
  bool get isAttemptClosed => code == 'ATTEMPT_CLOSED';
  bool get isRetryable =>
      isNetworkError ||
      statusCode == 408 ||
      statusCode == 429 ||
      (statusCode != null && statusCode! >= 500);

  String? fieldError(String fieldName) {
    for (final detail in details) {
      if (detail.field.toLowerCase() == fieldName.toLowerCase()) {
        return detail.message;
      }
    }
    return null;
  }

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, code: $code, message: $message, requestId: $requestId)';
}
