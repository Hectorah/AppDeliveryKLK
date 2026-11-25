import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_repository.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokenStorage);
  final ApiClient _api;
  final TokenStorage _tokenStorage;

  @override
  Future<AuthSession> login({required String user, required String password}) async {
    final res = await _api.post<dynamic>('/api/delivery/auth/login', data: {
      'usuario': user,
      'password': password,
    });
    final data = _asMap(res.data);
    final token = (data['token'] ?? '').toString();
    final refreshToken = (data['refresh_token'] ?? '').toString();

    if (token.isNotEmpty) await _tokenStorage.saveToken(token);
    if (refreshToken.isNotEmpty) await _tokenStorage.saveRefreshToken(refreshToken);

    return _mapSession(data, token: token, refreshToken: refreshToken, fallbackUser: user);
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.post<dynamic>('/api/delivery/auth/cambiar-contrasena', data: {
      'contrasena_actual': currentPassword,
      'contrasena_nueva': newPassword,
    });
  }

  @override
  Future<void> registerFcmToken(String fcmToken) async {
    if (fcmToken.trim().isEmpty) return;
    await _api.post<dynamic>('/api/delivery/auth/fcm-token', data: {
      'token_fcm': fcmToken.trim(),
    });
  }

  @override
  Future<void> logout() async {
    try {
      await _api.post<dynamic>('/api/delivery/auth/logout');
    } catch (_) {}
    await _tokenStorage.clear();
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final tenant = await _tokenStorage.readTenant();
    if (tenant != null && tenant.apiBaseUrl.isNotEmpty) {
      _api.updateBaseUrl(tenant.apiBaseUrl);
    }

    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) return null;

    try {
      final res = await _api.get<dynamic>('/api/delivery/auth/me');
      final data = _asMap(res.data);
      final refresh = await _tokenStorage.readRefreshToken() ?? '';
      return _mapSession(data, token: token, refreshToken: refresh);
    } catch (_) {
      await _tokenStorage.clear();
      return null;
    }
  }

  AuthSession _mapSession(
    Map<String, dynamic> data, {
    required String token,
    required String refreshToken,
    String fallbackUser = 'Repartidor',
  }) {
    final rep = (data['repartidor'] as Map?)?.cast<String, dynamic>() ?? data;
    final cfg = (data['configuracion'] as Map?)?.cast<String, dynamic>() ?? const {};

    final tipoVeh = (rep['tipo_vehiculo'] ?? '').toString();
    final placa = (rep['placa_vehiculo'] ?? '').toString();
    final vehicleLabel = [tipoVeh, placa].where((e) => e.isNotEmpty).join(' · ');

    return AuthSession(
      token: token,
      refreshToken: refreshToken,
      driverName: (rep['nombre_completo'] ?? fallbackUser).toString(),
      storeName: (cfg['nombre_comercial'] ?? rep['sucursal_nombre'] ?? 'Tienda').toString(),
      phone: (rep['telefono_contacto'] ?? '').toString(),
      vehicle: vehicleLabel.isEmpty ? 'Vehículo asignado' : vehicleLabel,
      tiendaId: (rep['sucursal_id'] ?? '').toString(),
      codigoTienda: (cfg['codigo_tienda'] ?? 'newmarket').toString(),
      socketUrl: (cfg['socket_url'] ?? '').toString(),
      requiresPasswordChange: data['requiere_cambio_contrasena'] == true ||
          rep['requiere_cambio_contrasena'] == true,
      showDriverAmount: cfg['mostrar_monto_repartidor'] == true,
      gpsIntervalSeconds: (cfg['intervalo_gps_segundos'] as num?)?.toInt() ?? 4,
      isOnline: rep['disponible'] == true,
    );
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data['data'] is Map ? (data['data'] as Map).cast<String, dynamic>() : data;
    }
    if (data is Map) return data.cast<String, dynamic>();
    return <String, dynamic>{};
  }
}
