import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StoredSession {
  final String accessToken;
  final String refreshToken;
  final DateTime accessTokenExpiresAt;
  final String sessionId;

  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
    required this.sessionId,
  });

  bool isExpiredOrNearExpiry(Duration buffer) {
    return DateTime.now().toUtc().isAfter(
      accessTokenExpiresAt.toUtc().subtract(buffer),
    );
  }
}

abstract class TokenStore {
  Future<StoredSession?> readSession();
  Future<void> saveSession(StoredSession session);
  Future<void> saveUserJson(Map<String, dynamic> userJson);
  Future<Map<String, dynamic>?> readUserJson();
  Future<void> clearAll();
}

class SecureTokenStorage implements TokenStore {
  static const _kAccessToken = 'eduflow_access_token';
  static const _kRefreshToken = 'eduflow_refresh_token';
  static const _kExpiresAt = 'eduflow_access_expires_at';
  static const _kSessionId = 'eduflow_session_id';
  static const _kUserJson = 'eduflow_user_json';

  final FlutterSecureStorage _storage;

  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  @override
  Future<StoredSession?> readSession() async {
    final accessToken = await _storage.read(key: _kAccessToken);
    final refreshToken = await _storage.read(key: _kRefreshToken);
    final expiresAtRaw = await _storage.read(key: _kExpiresAt);
    final sessionId = await _storage.read(key: _kSessionId);

    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      return null;
    }

    final expiresAt =
        DateTime.tryParse(expiresAtRaw ?? '') ??
        DateTime.now().toUtc().add(const Duration(minutes: 10));

    return StoredSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      accessTokenExpiresAt: expiresAt,
      sessionId: sessionId ?? '',
    );
  }

  @override
  Future<void> saveSession(StoredSession session) async {
    await Future.wait([
      _storage.write(key: _kAccessToken, value: session.accessToken),
      _storage.write(key: _kRefreshToken, value: session.refreshToken),
      _storage.write(
        key: _kExpiresAt,
        value: session.accessTokenExpiresAt.toUtc().toIso8601String(),
      ),
      _storage.write(key: _kSessionId, value: session.sessionId),
    ]);
  }

  @override
  Future<void> saveUserJson(Map<String, dynamic> userJson) async {
    await _storage.write(key: _kUserJson, value: jsonEncode(userJson));
  }

  @override
  Future<Map<String, dynamic>?> readUserJson() async {
    final raw = await _storage.read(key: _kUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearAll() async {
    await Future.wait([
      _storage.delete(key: _kAccessToken),
      _storage.delete(key: _kRefreshToken),
      _storage.delete(key: _kExpiresAt),
      _storage.delete(key: _kSessionId),
      _storage.delete(key: _kUserJson),
    ]);
  }
}
