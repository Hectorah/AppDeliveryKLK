import '../../../core/network/api_client.dart';
import '../domain/delivery.dart';
import '../domain/delivery_repository.dart';
import 'dto/delivery_dto.dart';

class ApiDeliveryRepository implements DeliveryRepository {
  ApiDeliveryRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<Delivery>> getDeliveries() async {
    final res = await _api.get<dynamic>('/api/delivery/entregas');
    final list = _extractList(res.data);
    return list
        .whereType<Map>()
        .map((e) => DeliveryDto.fromJson(e.cast<String, dynamic>()).toDomain())
        .toList();
  }

  @override
  Future<Delivery?> getById(String id) async {
    final res = await _api.get<dynamic>('/api/delivery/entregas/$id');
    final map = _extractMap(res.data);
    if (map == null) return null;
    return DeliveryDto.fromJson(map).toDomain();
  }

  @override
  Future<Delivery> advanceStatus(String id, {double? lat, double? lng}) async {
    final current = await getById(id);
    final next = current?.status.next?.apiValue;
    final res = await _api.patch<dynamic>(
      '/api/delivery/entregas/$id/estado',
      data: {
        'estado': next,
        'latitud': ?lat,
        'longitud': ?lng,
      },
    );
    final map = _extractMap(res.data);
    if (map == null) throw StateError('Respuesta inválida al avanzar estado');
    return DeliveryDto.fromJson(map).toDomain();
  }

  @override
  Future<Delivery> reportException({
    required String id,
    required String estado,
    required String motivo,
    double? lat,
    double? lng,
  }) async {
    final res = await _api.patch<dynamic>(
      '/api/delivery/entregas/$id/estado',
      data: {
        'estado': estado,
        'motivo_excepcion': motivo,
        'latitud': ?lat,
        'longitud': ?lng,
      },
    );
    final map = _extractMap(res.data);
    if (map == null) throw StateError('Respuesta inválida al reportar incidencia');
    return DeliveryDto.fromJson(map).toDomain();
  }

  @override
  Future<Delivery> confirmDelivery({
    required String id,
    required String pin,
    double? lat,
    double? lng,
  }) async {
    final res = await _api.post<dynamic>(
      '/api/delivery/entregas/$id/confirmar',
      data: {
        'codigo_pin': pin,
        'latitud': ?lat,
        'longitud': ?lng,
      },
    );
    final map = _extractMap(res.data);
    if (map == null) throw StateError('Respuesta inválida al confirmar entrega');
    return DeliveryDto.fromJson(map).toDomain();
  }

  @override
  Future<void> setAvailability(bool disponible) async {
    await _api.patch<dynamic>(
      '/api/delivery/repartidores/disponibilidad',
      data: {'disponible': disponible},
    );
  }

  @override
  Future<MyRidesSummary> getMyRides() async {
    final res = await _api.get<dynamic>('/api/delivery/repartidores/mis-carreras');
    final map = _extractMap(res.data) ?? const {};
    final resumen = (map['resumen'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawList = (map['carreras'] as List?) ?? const [];
    final showAmount = map['mostrar_monto_repartidor'] == true;

    return MyRidesSummary(
      showDriverAmount: showAmount,
      ridesToday: (resumen['carreras_hoy'] as num?)?.toInt() ?? 0,
      ridesWeek: (resumen['carreras_semana'] as num?)?.toInt() ?? 0,
      ridesTotal: (resumen['carreras_total'] as num?)?.toInt() ?? 0,
      ridesPending: (resumen['carreras_pendientes'] as num?)?.toInt() ?? 0,
      pendingAmount: showAmount
          ? (resumen['monto_pendiente_liquidar'] as num?)?.toDouble() ?? 0.0
          : null,
      rides: rawList.whereType<Map>().map((e) {
        final m = e.cast<String, dynamic>();
        return RideHistoryItem(
          id: (m['id'] ?? '').toString(),
          orderCode: (m['codigo_pedido'] ?? m['pedido_id'] ?? '').toString(),
          zone: (m['zona_entrega'] ?? 'Sin zona').toString(),
          deliveredAt: DateTime.tryParse((m['entregado_en'] ?? '').toString()) ?? DateTime.now(),
          liquidationStatus: (m['estado_liquidacion'] ?? 'PENDIENTE').toString(),
          driverAmount: showAmount
              ? (m['monto_pago_repartidor'] as num?)?.toDouble()
              : null,
        );
      }).toList(),
    );
  }

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;
    if (data is Map && data['data'] is List) return data['data'] as List;
    if (data is Map && data['entregas'] is List) return data['entregas'] as List;
    return const [];
  }

  Map<String, dynamic>? _extractMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      if (data['data'] is Map) return (data['data'] as Map).cast<String, dynamic>();
      if (data['entrega'] is Map) return (data['entrega'] as Map).cast<String, dynamic>();
      return data;
    }
    if (data is Map) return data.cast<String, dynamic>();
    return null;
  }
}
