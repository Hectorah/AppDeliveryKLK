import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TenantConfig {
  final String codigoTienda;
  final String nombreComercial;
  final String apiBaseUrl;
  final String socketUrl;
  final String? logoUrl;
  final String colorPrimario;

  const TenantConfig({
    required this.codigoTienda,
    required this.nombreComercial,
    required this.apiBaseUrl,
    required this.socketUrl,
    this.logoUrl,
    this.colorPrimario = '#CA1E38',
  });

  Map<String, dynamic> toJson() => {
        'codigo_tienda': codigoTienda,
        'nombre_comercial': nombreComercial,
        'api_base_url': apiBaseUrl,
        'socket_url': socketUrl,
        'logo_url': logoUrl,
        'color_primario': colorPrimario,
      };

  factory TenantConfig.fromJson(Map<String, dynamic> json) => TenantConfig(
        codigoTienda: (json['codigo_tienda'] ?? '').toString(),
        nombreComercial: (json['nombre_comercial'] ?? 'Tienda').toString(),
        apiBaseUrl: (json['api_base_url'] ?? '').toString(),
        socketUrl: (json['socket_url'] ?? '').toString(),
        logoUrl: json['logo_url']?.toString(),
        colorPrimario: (json['color_primario'] ?? '#CA1E38').toString(),
      );
}

class TokenStorage {
  static const _tokenKey = 'auth_token';
  static const _refreshKey = 'refresh_token';
  static const _tenantKey = 'tenant_config';
  static const _themeModeKey = 'theme_mode_pref';

  final FlutterSecureStorage _storage;

  const TokenStorage([this._storage = const FlutterSecureStorage()]);

  Future<void> saveThemeMode(String mode) =>
      _storage.write(key: _themeModeKey, value: mode);

  Future<String?> readThemeMode() => _storage.read(key: _themeModeKey);

  Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> saveRefreshToken(String token) =>
      _storage.write(key: _refreshKey, value: token);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  Future<void> saveTenant(TenantConfig tenant) =>
      _storage.write(key: _tenantKey, value: jsonEncode(tenant.toJson()));

  Future<TenantConfig?> readTenant() async {
    final raw = await _storage.read(key: _tenantKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return TenantConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearTenant() => _storage.delete(key: _tenantKey);

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _refreshKey);
  }
}
