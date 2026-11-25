class TrackingLocation {
  final String entregaId;
  final String? pedidoId;
  final double lat;
  final double lng;
  final double? rumbo;
  final double? velocidad;
  final double? precision;
  final DateTime timestamp;

  const TrackingLocation({
    required this.entregaId,
    this.pedidoId,
    required this.lat,
    required this.lng,
    this.rumbo,
    this.velocidad,
    this.precision,
    required this.timestamp,
  });

  Map<String, dynamic> toSocketPayload() => {
        'entrega_id': int.tryParse(entregaId) ?? entregaId,
        if (pedidoId != null && pedidoId!.isNotEmpty)
          'pedido_id': int.tryParse(pedidoId!) ?? pedidoId,
        'latitud': lat,
        'longitud': lng,
        'rumbo': rumbo,
        'velocidad': velocidad,
        if (precision != null) 'precision': precision,
        'timestamp': timestamp.toIso8601String(),
      };

  factory TrackingLocation.fromMap(Map<String, dynamic> map) {
    double toD(dynamic v) => v is num ? v.toDouble() : double.parse(v.toString());
    return TrackingLocation(
      entregaId: (map['entrega_id'] ?? '').toString(),
      pedidoId: map['pedido_id']?.toString(),
      lat: toD(map['latitud']),
      lng: toD(map['longitud']),
      rumbo: map['rumbo'] == null ? null : toD(map['rumbo']),
      velocidad: map['velocidad'] == null ? null : toD(map['velocidad']),
      precision: map['precision'] == null ? null : toD(map['precision']),
      timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class DeliveryStatusEvent {
  final String entregaId;
  final String pedidoId;
  final String estado;
  final DateTime timestamp;

  const DeliveryStatusEvent({
    required this.entregaId,
    required this.pedidoId,
    required this.estado,
    required this.timestamp,
  });

  factory DeliveryStatusEvent.fromMap(Map<String, dynamic> map) {
    return DeliveryStatusEvent(
      entregaId: (map['entrega_id'] ?? '').toString(),
      pedidoId: (map['pedido_id'] ?? '').toString(),
      estado: (map['estado'] ?? '').toString(),
      timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}
