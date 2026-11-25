import '../../domain/delivery.dart';
import '../../domain/delivery_status.dart';

class DeliveryDto {
  final Map<String, dynamic> json;
  DeliveryDto(this.json);

  factory DeliveryDto.fromJson(Map<String, dynamic> json) => DeliveryDto(json);

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  static int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  static String _str(dynamic v, [String fallback = '']) =>
      v == null ? fallback : v.toString();

  Delivery toDomain() {
    final storeJson = (json['tienda'] as Map?)?.cast<String, dynamic>() ?? const {};
    final customerJson = (json['cliente'] as Map?)?.cast<String, dynamic>() ?? const {};
    final destJson = (json['destino'] as Map?)?.cast<String, dynamic>() ?? customerJson;
    final itemsJson = (json['items'] as List?) ?? const [];

    return Delivery(
      id: _str(json['id'] ?? json['entrega_id']),
      pedidoId: _str(json['pedido_id']),
      orderCode: _str(json['codigo_pedido'] ?? json['pedido_codigo'] ?? json['pedido_id']),
      status: DeliveryStatus.fromApi(_str(json['estado'], 'pendiente_asignacion')),
      store: DeliveryStore(
        name: _str(storeJson['nombre'], 'Tienda'),
        address: _str(storeJson['direccion']),
        lat: _toDouble(storeJson['latitud']) ?? 0,
        lng: _toDouble(storeJson['longitud']) ?? 0,
      ),
      customer: DeliveryCustomer(
        name: _str(customerJson['nombre'], 'Cliente'),
        phone: _str(customerJson['telefono']),
        address: _str(destJson['direccion'] ?? customerJson['direccion']),
        reference: _str(destJson['referencia'] ?? customerJson['referencia']),
        lat: _toDouble(destJson['latitud'] ?? customerJson['latitud']) ?? 0,
        lng: _toDouble(destJson['longitud'] ?? customerJson['longitud']) ?? 0,
      ),
      items: itemsJson.whereType<Map>().map((e) {
        final m = e.cast<String, dynamic>();
        return DeliveryOrderItem(
          name: _str(m['nombre'] ?? m['descripcion'], 'Producto'),
          qty: _toInt(m['cantidad']) ?? 1,
        );
      }).toList(),
      zone: _str(json['zona_entrega'] ?? destJson['zona']),
      createdAt: DateTime.tryParse(_str(json['creado_en'])) ?? DateTime.now(),
      pinCode: _str(json['codigo_pin']),
      driverAmount: _toDouble(json['monto_pago_repartidor']),
      liquidationStatus: _str(json['estado_liquidacion'], 'PENDIENTE'),
      distanceKm: _toDouble(json['distancia_km']),
      etaMinutes: _toInt(json['eta_minutos']),
    );
  }
}
