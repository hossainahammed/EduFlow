import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:edu_flow/features/auth/data/models/user_model.dart';

class AuthRepository {
  final ApiClient _apiClient;
  final TokenStore _tokenStore;
  final DeviceInfoPlugin _deviceInfo;

  AuthRepository({
    required ApiClient apiClient,
    required TokenStore tokenStore,
    DeviceInfoPlugin? deviceInfo,
  }) : _apiClient = apiClient,
       _tokenStore = tokenStore,
       _deviceInfo = deviceInfo ?? DeviceInfoPlugin();

  Future<String> resolveDeviceName() async {
    try {
      if (Platform.isAndroid) {
        final info = await _deviceInfo.androidInfo;
        final brand = info.brand.trim();
        final model = info.model.trim();
        final name = '$brand $model'.trim();
        return name.isEmpty ? 'Android Device' : name;
      }
      if (Platform.isIOS) {
        final info = await _deviceInfo.iosInfo;
        return info.utsname.machine;
      }
    } catch (_) {
      // Fallback safely on unsupported environments/tests
    }
    return 'EduFlow Mobile';
  }

  Future<AuthSessionModel> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final deviceName = await resolveDeviceName();
    final response = await _apiClient.post(
      ApiEndpoints.register,
      requiresAuth: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'deviceName': deviceName,
      },
    );
    final auth = AuthSessionModel.fromJson(
      response.data as Map<String, dynamic>,
    );
    await _persistSession(auth);
    return auth;
  }

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    final deviceName = await resolveDeviceName();
    final response = await _apiClient.post(
      ApiEndpoints.login,
      requiresAuth: false,
      body: {
        'email': email.trim(),
        'password': password,
        'deviceName': deviceName,
      },
    );
    final auth = AuthSessionModel.fromJson(
      response.data as Map<String, dynamic>,
    );
    await _persistSession(auth);
    return auth;
  }

  Future<void> _persistSession(AuthSessionModel auth) async {
    await _tokenStore.saveSession(
      StoredSession(
        accessToken: auth.accessToken,
        refreshToken: auth.refreshToken,
        accessTokenExpiresAt: auth.accessTokenExpiresAt,
        sessionId: auth.sessionId,
      ),
    );
    await _tokenStore.saveUserJson(auth.user.toJson());
  }

  Future<UserModel?> loadCachedUser() async {
    final json = await _tokenStore.readUserJson();
    if (json == null) return null;
    return UserModel.fromJson(json);
  }

  Future<bool> hasStoredSession() async {
    final session = await _tokenStore.readSession();
    return session != null;
  }

  Future<void> clearLocalSession() => _tokenStore.clearAll();

  Future<void> forgotPassword({required String email}) async {
    await _apiClient.post(
      ApiEndpoints.forgotPassword,
      requiresAuth: false,
      body: {'email': email.trim()},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _apiClient.post(
      ApiEndpoints.resetPassword,
      requiresAuth: false,
      body: {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
  }
}
