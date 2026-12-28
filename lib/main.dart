import 'package:edu_flow/app/bindings/initial_binding.dart';
import 'package:edu_flow/app/routes/app_pages.dart';
import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/app/theme/app_theme.dart';
import 'package:edu_flow/app/theme/theme_controller.dart';
import 'package:edu_flow/core/constants/app_constants.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await _bootstrapServices();

  runApp(const EduFlowApp());
}

Future<void> _bootstrapServices() async {
  Get.put<TokenStore>(SecureTokenStorage(), permanent: true);
  Get.put<AppDatabase>(AppDatabase(), permanent: true);
  await Get.putAsync<ThemeController>(
    () => ThemeController().init(),
    permanent: true,
  );
  await Get.putAsync<ConnectivityService>(
    () => ConnectivityService().init(),
    permanent: true,
  );
}

class EduFlowApp extends StatelessWidget {
  const EduFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return Obx(
      () => GetMaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeController.themeMode.value,
        initialBinding: InitialBinding(),
        initialRoute: AppRoutes.splash,
        getPages: AppPages.pages,
        defaultTransition: Transition.cupertino,
      ),
    );
  }
}
