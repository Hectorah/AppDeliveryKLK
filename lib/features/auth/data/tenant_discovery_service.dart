import 'dart:convert';
import 'package:dio/dio.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/token_storage.dart';

class TenantLinkPayload {
  final String codigoTienda;
  final String? suggestedUser;
  const TenantLinkPayload({required this.codigoTienda, this.suggestedUser});
}

class TenantDiscoveryService {
  TenantDiscoveryService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 10),
              ),
            );

  final Dio _dio;

  /// Interpreta tanto un código corto ("NEWMARKET") como el JSON de un QR generado por el Panel Admin.
  TenantLinkPayload parseInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, dynamic>) {
          final code = (decoded['codigo_tienda'] ?? '').toString().trim();
          final user = decoded['usuario']?.toString().trim();
          if (code.isNotEmpty) {
            return TenantLinkPayload(
              codigoTienda: code.toLowerCase(),
              suggestedUser: (user != null && user.isNotEmpty) ? user : null,
            );
          }
        }
      } catch (_) {}
    }
    return TenantLinkPayload(codigoTienda: trimmed.toLowerCase());
  }

  /// Consulta el Registro Central de Tenants en tracking_service (GET /api/tenants/:codigo).
  Future<TenantConfig> resolveTenant(String codigoTienda) async {
    final code = codigoTienda.trim().toLowerCase();
    if (code.isEmpty) {
      throw StateError('Ingresa el código de tu tienda o escanea el QR.');
    }

    if (AppEnv.useMocks) {
      return TenantConfig(
        codigoTienda: code,
        nombreComercial: 'Newmarket Demo ($code)',
        apiBaseUrl: AppEnv.apiBaseUrl,
        socketUrl: AppEnv.socketBaseUrl,
      );
    }

    final base = AppEnv.socketBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final res = await _dio.get<dynamic>('$base/api/tenants/$code');
    final body = res.data;
    final data = (body is Map && body['data'] is Map)
        ? (body['data'] as Map).cast<String, dynamic>()
        : (body is Map ? body.cast<String, dynamic>() : null);

    if (data == null || (data['api_base_url'] ?? '').toString().isEmpty) {
      throw StateError('No se pudo resolver la configuración de la tienda "$code".');
    }
    return TenantConfig.fromJson(data);
  }
}
