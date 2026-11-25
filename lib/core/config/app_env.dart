class AppEnv {
  AppEnv._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.tu-dominio.com',
  );

  static const String socketBaseUrl = String.fromEnvironment(
    'SOCKET_BASE_URL',
    defaultValue: 'https://tracking.tu-dominio.com',
  );

  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );

  static const bool useMocks = bool.fromEnvironment(
    'USE_MOCKS',
    defaultValue: true,
  );

  static const int gpsIntervalSeconds = int.fromEnvironment(
    'GPS_INTERVAL_SECONDS',
    defaultValue: 4,
  );

  static const int gpsDistanceFilterMeters = int.fromEnvironment(
    'GPS_DISTANCE_FILTER_METERS',
    defaultValue: 10,
  );
}
