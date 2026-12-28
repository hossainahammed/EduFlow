import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/features/auth/data/models/user_model.dart';
import 'package:edu_flow/features/auth/data/repositories/auth_repository.dart';
import 'package:get/get.dart';

class AuthController extends GetxController {
  final AuthRepository _authRepository;
  final AppDatabase _appDatabase;

  AuthController({
    required AuthRepository authRepository,
    required AppDatabase appDatabase,
  }) : _authRepository = authRepository,
       _appDatabase = appDatabase;

  final Rxn<UserModel> currentUser = Rxn<UserModel>();
  final RxBool isSubmitting = false.obs;
  final Rxn<ApiException> lastError = Rxn<ApiException>();

  Future<bool> bootstrapSession() async {
    final hasSession = await _authRepository.hasStoredSession();
    if (!hasSession) return false;
    currentUser.value = await _authRepository.loadCachedUser();
    return true;
  }

  void clearError() {
    lastError.value = null;
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      final session = await _authRepository.login(
        email: email,
        password: password,
      );
      currentUser.value = session.user;
      Get.offAllNamed(AppRoutes.mainShell);
    } on ApiException catch (e) {
      lastError.value = e;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      final session = await _authRepository.register(
        name: name,
        email: email,
        password: password,
      );
      currentUser.value = session.user;
      Get.offAllNamed(AppRoutes.mainShell);
    } on ApiException catch (e) {
      lastError.value = e;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> requestPasswordReset(String email) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      await _authRepository.forgotPassword(email: email);
      return true;
    } on ApiException catch (e) {
      lastError.value = e;
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      await _authRepository.resetPassword(
        email: email,
        code: code,
        newPassword: newPassword,
      );
      return true;
    } on ApiException catch (e) {
      lastError.value = e;
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> signOutLocally() async {
    await _authRepository.clearLocalSession();
    await _appDatabase.clearUserData();
    currentUser.value = null;
    Get.offAllNamed(AppRoutes.login);
  }
}
