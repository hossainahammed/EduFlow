class AppConstants {
  AppConstants._();

  static const String appName = 'EduFlow';
  static const Duration requestTimeout = Duration(seconds: 20);
  static const Duration downloadTimeout = Duration(seconds: 30);
  static const Duration progressSyncInterval = Duration(seconds: 12);
  static const Duration proactiveRefreshBuffer = Duration(seconds: 60);
  static const int syncPullLimit = 200;
  static const int maxRetryAttempts = 3;
}
