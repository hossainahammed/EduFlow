import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:edu_flow/features/auth/data/repositories/auth_repository.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
import 'package:edu_flow/features/profile/data/repositories/profile_repository.dart';
import 'package:edu_flow/features/profile/presentation/controllers/profile_controller.dart';
import 'package:get/get.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    final tokenStore = Get.find<TokenStore>();
    final database = Get.find<AppDatabase>();

    final apiClient = Get.put<ApiClient>(
      ApiClient(
        tokenStore: tokenStore,
        onSessionExpired: () {
          if (Get.currentRoute != AppRoutes.login) {
            Get.offAllNamed(AppRoutes.login);
            Get.snackbar(
              'Session expired',
              'Please sign in again to continue learning.',
              snackPosition: SnackPosition.BOTTOM,
            );
          }
        },
      ),
      permanent: true,
    );

    final authRepo = Get.put<AuthRepository>(
      AuthRepository(apiClient: apiClient, tokenStore: tokenStore),
      permanent: true,
    );

    final authController = Get.put<AuthController>(
      AuthController(authRepository: authRepo, appDatabase: database),
      permanent: true,
    );

    final profileRepo = Get.put<ProfileRepository>(
      ProfileRepository(apiClient: apiClient, tokenStore: tokenStore),
      permanent: true,
    );

    Get.put<ProfileController>(
      ProfileController(
        profileRepository: profileRepo,
        authController: authController,
      ),
      permanent: true,
    );
  }
}
