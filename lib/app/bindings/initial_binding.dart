import 'package:get/get.dart';

import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<ApiClient>(
      ApiClient(
        tokenStore: Get.find<TokenStore>(),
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
  }
}
