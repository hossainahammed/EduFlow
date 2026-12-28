class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl = 'https://jobs-task-api.bornocode.com/api/v1';
  static const String wsUrl = 'wss://jobs-task-api.bornocode.com/ws';

  // Auth
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String logoutAll = '/auth/logout-all';
  static const String sessions = '/auth/sessions';
  static String sessionById(String id) => '/auth/sessions/$id';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';

  // Profile
  static const String me = '/me';
  static const String changePassword = '/me/password';

  // Courses & Lessons
  static const String courses = '/courses';
  static String courseById(String id) => '/courses/$id';
  static String courseLessons(String id) => '/courses/$id/lessons';
  static String lessonById(String id) => '/lessons/$id';

  // Learning & Progress
  static const String myCourses = '/me/courses';
  static String courseEnroll(String id) => '/courses/$id/enroll';
  static String lessonProgress(String id) => '/lessons/$id/progress';
  static String courseProgress(String id) => '/courses/$id/progress';

  // Media Player & Downloads
  static String lessonPlayback(String id) => '/lessons/$id/playback';
  static String mediaStream(String id) => '/media/$id/stream';

  // Payments
  static String courseCheckout(String id) => '/courses/$id/checkout';
  static String orderById(String id) => '/orders/$id';
  static const String myOrders = '/me/orders';
  static const String paymentResultPath = '/payments/result';

  // Quizzes
  static String courseQuizzes(String id) => '/courses/$id/quizzes';
  static String quizById(String id) => '/quizzes/$id';
  static String quizAttempts(String id) => '/quizzes/$id/attempts';
  static String attemptById(String id) => '/attempts/$id';
  static String attemptAnswers(String id) => '/attempts/$id/answers';
  static String attemptSubmit(String id) => '/attempts/$id/submit';

  // Offline Sync
  static const String syncPull = '/sync/pull';
  static const String syncPush = '/sync/push';

  // System
  static const String health = '/health';
}
