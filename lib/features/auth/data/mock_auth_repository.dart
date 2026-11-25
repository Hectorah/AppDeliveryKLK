import '../domain/auth_repository.dart';

class MockAuthRepository implements AuthRepository {
  AuthSession? _session;

  @override
  Future<AuthSession> login({required String user, required String password}) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (user.trim().isEmpty || password.trim().isEmpty) {
      throw StateError('Ingresa usuario y contraseña');
    }
    final name = user.contains('@') ? user.split('@').first : user;
    _session = AuthSession(
      token: 'mock-token',
      driverName: name.isEmpty ? 'Repartidor KLK' : name,
      storeName: 'Newmarket Casarapa',
      phone: '+58 414-0000000',
      vehicle: 'Moto · ABC-123',
      tiendaId: 'SUC001',
      codigoTienda: 'newmarket',
      requiresPasswordChange: false,
      showDriverAmount: true,
      gpsIntervalSeconds: 4,
      isOnline: true,
    );
    return _session!;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Future<void> registerFcmToken(String fcmToken) async {}

  @override
  Future<void> logout() async {
    _session = null;
  }

  @override
  Future<AuthSession?> restoreSession() async => _session;
}
