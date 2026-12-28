import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/core/network/connectivity_service.dart';
import 'package:edu_flow/core/storage/app_database.dart';
import 'package:edu_flow/core/storage/learning_dao.dart';
import 'package:edu_flow/core/storage/secure_token_storage.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/auth/data/repositories/auth_repository.dart';
import 'package:edu_flow/features/auth/presentation/controllers/auth_controller.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:edu_flow/features/courses/presentation/controllers/courses_controller.dart';
import 'package:edu_flow/features/downloads/presentation/controllers/download_controller.dart';
import 'package:edu_flow/features/home/presentation/controllers/home_controller.dart';
import 'package:edu_flow/features/payments/data/repositories/payments_repository.dart';
import 'package:edu_flow/features/player/data/repositories/player_repository.dart';
import 'package:edu_flow/features/profile/data/repositories/profile_repository.dart';
import 'package:edu_flow/features/profile/presentation/controllers/profile_controller.dart';
import 'package:edu_flow/features/quizzes/data/repositories/quiz_repository.dart';
import 'package:get/get.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    final tokenStore = Get.find<TokenStore>();
    final database = Get.find<AppDatabase>();
    final connectivity = Get.find<ConnectivityService>();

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

    final learningDao = Get.put<LearningDao>(
      LearningDao(appDatabase: database),
      permanent: true,
    );

    final syncService = Get.put<SyncService>(
      SyncService(
        apiClient: apiClient,
        appDatabase: database,
        learningDao: learningDao,
        connectivity: connectivity,
      ),
      permanent: true,
    );
    syncService.initialize();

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

    final coursesRepo = Get.put<CoursesRepository>(
      CoursesRepository(
        apiClient: apiClient,
        learningDao: learningDao,
        connectivity: connectivity,
        syncService: syncService,
      ),
      permanent: true,
    );

    Get.put<HomeController>(
      HomeController(
        coursesRepository: coursesRepo,
        learningDao: learningDao,
        syncService: syncService,
      ),
      permanent: true,
    );

    Get.put<CoursesController>(
      CoursesController(
        repository: coursesRepo,
        syncService: syncService,
      ),
      permanent: true,
    );

    final playerRepo = Get.put<PlayerRepository>(
      PlayerRepository(
        apiClient: apiClient,
        learningDao: learningDao,
        connectivity: connectivity,
        syncService: syncService,
      ),
      permanent: true,
    );

    Get.put<DownloadController>(
      DownloadController(
        appDatabase: database,
        playerRepository: playerRepo,
        learningDao: learningDao,
      ),
      permanent: true,
    );

    Get.put<PaymentsRepository>(
      PaymentsRepository(apiClient: apiClient),
      permanent: true,
    );

    Get.put<QuizRepository>(
      QuizRepository(apiClient: apiClient, appDatabase: database),
      permanent: true,
    );
  }
}
