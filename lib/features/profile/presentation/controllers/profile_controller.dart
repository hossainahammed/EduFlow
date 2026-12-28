import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/features/auth/data/models/user_model.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
import 'package:edu_flow/features/profile/data/repositories/profile_repository.dart';
import 'package:get/get.dart';

class ProfileController extends GetxController {
  final ProfileRepository _profileRepository;
  final AuthController _authController;

  ProfileController({
    required ProfileRepository profileRepository,
    required AuthController authController,
  }) : _profileRepository = profileRepository,
       _authController = authController;

  final RxBool isLoadingProfile = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool isLoadingSessions = false.obs;
  final RxList<DeviceSessionModel> sessions = <DeviceSessionModel>[].obs;
  final Rxn<ApiException> sessionsError = Rxn<ApiException>();

  UserModel? get user => _authController.currentUser.value;

  Future<void> refreshProfile() async {
    isLoadingProfile.value = true;
    try {
      final fetched = await _profileRepository.fetchProfile();
      _authController.currentUser.value = fetched;
    } on ApiException {
      // Keep cached user visible when offline or network fails
    } finally {
      isLoadingProfile.value = false;
    }
  }

  Future<bool> updateName(String name) async {
    isSaving.value = true;
    try {
      final updated = await _profileRepository.updateProfile(name: name);
      _authController.currentUser.value = updated;
      Get.snackbar(
        'Profile updated',
        'Your display name has been updated.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } on ApiException catch (e) {
      Get.snackbar(
        'Update failed',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    isSaving.value = true;
    try {
      await _profileRepository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      Get.snackbar(
        'Password changed',
        'All other devices have been signed out for security.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } on ApiException catch (e) {
      Get.snackbar(
        'Could not change password',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> loadSessions() async {
    isLoadingSessions.value = true;
    sessionsError.value = null;
    try {
      sessions.assignAll(await _profileRepository.fetchSessions());
    } on ApiException catch (e) {
      sessionsError.value = e;
    } finally {
      isLoadingSessions.value = false;
    }
  }

  Future<void> revokeSession(DeviceSessionModel session) async {
    try {
      await _profileRepository.revokeSession(session.id);
      if (session.isCurrent) {
        await _authController.signOutLocally();
        return;
      }
      sessions.removeWhere((s) => s.id == session.id);
      Get.snackbar(
        'Device removed',
        '${session.deviceName} has been signed out.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } on ApiException catch (e) {
      Get.snackbar(
        'Action failed',
        e.message,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> logoutAllDevices() async {
    try {
      await _profileRepository.logoutAllDevices();
    } on ApiException {
      // Proceed with local sign-out even if request fails while offline
    }
    await _authController.signOutLocally();
  }

  Future<void> logoutCurrentDevice() async {
    await _authController.signOutLocally();
  }
}
