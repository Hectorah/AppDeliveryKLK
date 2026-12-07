class TrackingLocation {
  final String entregaId;
  final String? pedidoId;
  final double lat;
  final double lng;
  final double? destinoLat;
  final double? destinoLng;
  final double? rumbo;
  final double? velocidad;
  final double? precision;
  final int? distanciaRestanteMetros;
  final int? etaSegundos;
  final DateTime timestamp;

  const TrackingLocation({
    required this.entregaId,
    this.pedidoId,
    required this.lat,
    required this.lng,
    this.destinoLat,
    this.destinoLng,
    this.rumbo,
    this.velocidad,
    this.precision,
    this.distanciaRestanteMetros,
    this.etaSegundos,
    required this.timestamp,
  });

  Map<String, dynamic> toSocketPayload() => {
        'entrega_id': int.tryParse(entregaId) ?? entregaId,
        if (pedidoId != null && pedidoId!.isNotEmpty)
          'pedido_id': int.tryParse(pedidoId!) ?? pedidoId,
        'latitud': lat,
        'longitud': lng,
        'destino_lat': ?destinoLat,
        'destino_lng': ?destinoLng,
        'rumbo': rumbo,
        'velocidad': velocidad,
        'precision': ?precision,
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
      distanciaRestanteMetros: (map['distancia_restante_metros'] as num?)?.round(),
      etaSegundos: (map['eta_segundos'] as num?)?.round(),
      timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

class RouteStep {
  final String instruction;
  final String streetName;
  final int distanceMeters;
  final String maneuverType;
  final String maneuverModifier;
  final double lat;
  final double lng;

  const RouteStep({
    required this.instruction,
    required this.streetName,
    required this.distanceMeters,
    required this.maneuverType,
    required this.maneuverModifier,
    required this.lat,
    required this.lng,
  });

  factory RouteStep.fromMap(Map<String, dynamic> map) => RouteStep(
        instruction: (map['instruction'] ?? 'Continúa recto').toString(),
        streetName: (map['street_name'] ?? '').toString(),
        distanceMeters: (map['distance_meters'] as num?)?.round() ?? 0,
        maneuverType: (map['maneuver_type'] ?? 'continue').toString(),
        maneuverModifier: (map['maneuver_modifier'] ?? 'straight').toString(),
        lat: (map['lat'] as num?)?.toDouble() ?? 0,
        lng: (map['lng'] as num?)?.toDouble() ?? 0,
      );
}

class RouteUpdateEvent {
  final String entregaId;
  final String pedidoId;
  final String encodedPolyline;
  final int distanceMeters;
  final int etaSeconds;
  final List<RouteStep> steps;
  final String provider;

  const RouteUpdateEvent({
    required this.entregaId,
    required this.pedidoId,
    required this.encodedPolyline,
    required this.distanceMeters,
    required this.etaSeconds,
    this.steps = const [],
    required this.provider,
  });

  factory RouteUpdateEvent.fromMap(Map<String, dynamic> map) {
    final rawSteps = (map['steps'] as List?) ?? const [];
    return RouteUpdateEvent(
      entregaId: (map['entrega_id'] ?? '').toString(),
      pedidoId: (map['pedido_id'] ?? '').toString(),
      encodedPolyline: (map['encoded_polyline'] ?? '').toString(),
      distanceMeters: (map['distancia_metros'] as num?)?.round() ?? 0,
      etaSeconds: (map['eta_segundos'] as num?)?.round() ?? 60,
      steps: rawSteps
          .whereType<Map>()
          .map((e) => RouteStep.fromMap(e.cast<String, dynamic>()))
          .toList(),
      provider: (map['provider'] ?? 'osrm').toString(),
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

class DeliveryChatMessage {
  final String id;
  final String entregaId;
  final String pedidoId;
  final String emisorTipo; // 'CLIENTE' | 'REPARTIDOR'
  final String emisorNombre;
  final String mensaje;
  final DateTime timestamp;

  const DeliveryChatMessage({
    required this.id,
    required this.entregaId,
    required this.pedidoId,
    required this.emisorTipo,
    required this.emisorNombre,
    required this.mensaje,
    required this.timestamp,
  });

  bool get isFromDriver => emisorTipo.toUpperCase() == 'REPARTIDOR';
  bool get isSystem => emisorTipo.toUpperCase() == 'SISTEMA';

  factory DeliveryChatMessage.fromMap(Map<String, dynamic> map) {
    return DeliveryChatMessage(
      id: (map['id'] ?? '').toString(),
      entregaId: (map['entrega_id'] ?? '').toString(),
      pedidoId: (map['pedido_id'] ?? '').toString(),
      emisorTipo: (map['emisor_tipo'] ?? 'CLIENTE').toString(),
      emisorNombre: (map['emisor_nombre'] ?? 'Usuario').toString(),
      mensaje: (map['mensaje'] ?? '').toString(),
      timestamp:
          DateTime.tryParse((map['timestamp'] ?? '').toString())?.toLocal() ??
          DateTime.now(),
    );
  }
}
