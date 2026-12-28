import 'package:get/get.dart';

import 'package:edu_flow/app/routes/app_routes.dart';
import 'package:edu_flow/features/auth/presentation/views/forgot_password_view.dart';
import 'package:edu_flow/features/auth/presentation/views/login_view.dart';
import 'package:edu_flow/features/auth/presentation/views/register_view.dart';
import 'package:edu_flow/features/auth/presentation/views/splash_view.dart';
import 'package:edu_flow/features/courses/presentation/views/course_detail_view.dart';
import 'package:edu_flow/features/home/presentation/views/main_shell_view.dart';
import 'package:edu_flow/features/payments/presentation/views/checkout_view.dart';
import 'package:edu_flow/features/payments/presentation/views/orders_view.dart';
import 'package:edu_flow/features/player/presentation/views/lesson_player_view.dart';
import 'package:edu_flow/features/profile/presentation/views/sessions_view.dart';
import 'package:edu_flow/features/quizzes/presentation/views/quiz_runner_view.dart';

class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashView(),
    ),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterView(),
    ),
    GetPage(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordView(),
    ),
    GetPage(
      name: AppRoutes.mainShell,
      page: () => const MainShellView(),
    ),
    GetPage(
      name: AppRoutes.courseDetail,
      page: () => const CourseDetailView(),
    ),
    GetPage(
      name: AppRoutes.lessonPlayer,
      page: () => const LessonPlayerView(),
    ),
    GetPage(
      name: AppRoutes.checkout,
      page: () => const CheckoutView(),
    ),
    GetPage(
      name: AppRoutes.orders,
      page: () => const OrdersView(),
    ),
    GetPage(
      name: AppRoutes.quizRunner,
      page: () => const QuizRunnerView(),
    ),
    GetPage(
      name: AppRoutes.sessions,
      page: () => const SessionsView(),
    ),
  ];
}
