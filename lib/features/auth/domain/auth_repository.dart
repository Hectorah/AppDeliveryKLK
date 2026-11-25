class AuthSession {
  final String token;
  final String refreshToken;
  final String driverName;
  final String storeName;
  final String phone;
  final String vehicle;
  final String tiendaId;
  final String codigoTienda;
  final String socketUrl;
  final bool requiresPasswordChange;
  final bool showDriverAmount;
  final int gpsIntervalSeconds;
  final bool isOnline;

  const AuthSession({
    required this.token,
    this.refreshToken = '',
    required this.driverName,
    required this.storeName,
    required this.phone,
    required this.vehicle,
    required this.tiendaId,
    this.codigoTienda = 'newmarket',
    this.socketUrl = '',
    this.requiresPasswordChange = false,
    this.showDriverAmount = false,
    this.gpsIntervalSeconds = 4,
    this.isOnline = false,
  });
}

abstract class AuthRepository {
  Future<AuthSession> login({required String user, required String password});
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> registerFcmToken(String fcmToken);
  Future<void> logout();
  Future<AuthSession?> restoreSession();
}
