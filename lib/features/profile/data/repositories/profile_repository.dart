import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:edu_flow/features/auth/data/models/user_model.dart';

class ProfileRepository {
  final ApiClient _apiClient;
  final TokenStore _tokenStore;

  ProfileRepository({
    required ApiClient apiClient,
    required TokenStore tokenStore,
  }) : _apiClient = apiClient,
       _tokenStore = tokenStore;

  Future<UserModel> fetchProfile() async {
    final response = await _apiClient.get(ApiEndpoints.me);
    final user = UserModel.fromJson(response.data as Map<String, dynamic>);
    await _tokenStore.saveUserJson(user.toJson());
    return user;
  }

  Future<UserModel> updateProfile({required String name}) async {
    final response = await _apiClient.patch(
      ApiEndpoints.me,
      body: {'name': name.trim()},
    );
    final user = UserModel.fromJson(response.data as Map<String, dynamic>);
    await _tokenStore.saveUserJson(user.toJson());
    return user;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _apiClient.post(
      ApiEndpoints.changePassword,
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  Future<List<DeviceSessionModel>> fetchSessions() async {
    final response = await _apiClient.get(ApiEndpoints.sessions);
    final list = response.data as List<dynamic>? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DeviceSessionModel.fromJson)
        .toList();
  }

  Future<void> revokeSession(String sessionId) async {
    await _apiClient.delete(ApiEndpoints.sessionById(sessionId));
  }

  Future<void> logoutAllDevices() async {
    await _apiClient.post(ApiEndpoints.logoutAll);
  }
}
