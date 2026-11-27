import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/token_storage.dart';
import '../../tracking/data/location_service.dart';
import '../../tracking/data/tracking_socket_service.dart';
import '../../tracking/domain/tracking_models.dart';
import '../domain/delivery.dart';
import '../domain/delivery_repository.dart';
import '../domain/delivery_status.dart';
import 'widgets/ridery_driver_map_widgets.dart';

class DeliveryController extends ChangeNotifier {
  DeliveryController(
    this._repository, {
    required TokenStorage tokenStorage,
    required LocationService locationService,
    required TrackingSocketService trackingSocket,
  }) : _tokenStorage = tokenStorage,
       _locationService = locationService,
       _trackingSocket = trackingSocket {
    _locSub = _locationService.stream.listen(_onLocationPoint);
    _routeSub = _trackingSocket.routeUpdates.listen(_onRouteUpdate);
    _chatSub = _trackingSocket.chatMessages.listen(_onChatMessage);
    _chatHistSub = _trackingSocket.chatHistories.listen(_onChatHistory);
  }

  final DeliveryRepository _repository;
  final TokenStorage _tokenStorage;
  final LocationService _locationService;
  final TrackingSocketService _trackingSocket;
  final Dio _routeDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 9),
    ),
  );

  StreamSubscription<LocationPoint>? _locSub;
  StreamSubscription<RouteUpdateEvent>? _routeSub;
  StreamSubscription<DeliveryChatMessage>? _chatSub;
  StreamSubscription<({String pedidoId, List<DeliveryChatMessage> messages})>?
      _chatHistSub;

  bool isOnline = true;
  bool isLoading = false;
  bool isAdvancing = false;
  bool isTrackingActive = false;
  String? error;
  List<Delivery> deliveries = [];
  MyRidesSummary? myRides;

  // Estado de navegación y ruta real por calles (OSRM vía tracking_service)
  LocationPoint? lastLocationPoint;
  List<LatLng> activeRoutePoints = const [];
  List<RouteStep> activeRouteSteps = const [];
  bool activeRouteIsReal = false;
  int? activeDistanceMeters;
  int? activeEtaSeconds;
  String? _loadedPreviewForDeliveryId;
  bool _loadingPreview = false;
  bool _syncedRouteToGps = false;

  // Estado del chat en tiempo real (en_tienda -> en_camino)
  final Map<String, List<DeliveryChatMessage>> _chatByPedidoId = {};
  final Map<String, int> _unreadByPedidoId = {};
  String? _openChatPedidoId;

  bool canChat(Delivery d) =>
      d.status == DeliveryStatus.enTienda || d.status == DeliveryStatus.enCamino;

  List<DeliveryChatMessage> messagesForPedido(String pedidoId) =>
      _chatByPedidoId[pedidoId] ?? const [];

  int unreadCountForPedido(String pedidoId) => _unreadByPedidoId[pedidoId] ?? 0;

  void setOpenChatPedido(String? pedidoId) {
    _openChatPedidoId = pedidoId;
    if (pedidoId != null && pedidoId.isNotEmpty) {
      _unreadByPedidoId[pedidoId] = 0;
      _trackingSocket.joinOrderRoom(pedidoId: pedidoId);
      notifyListeners();
    }
  }

  Future<String?> sendChatMessage(Delivery delivery, String text) async {
    if (!canChat(delivery)) {
      return 'El chat solo está disponible desde "En tienda" hasta "En camino".';
    }
    _trackingSocket.joinOrderRoom(pedidoId: delivery.pedidoId);
    return _trackingSocket.sendChatMessage(
      pedidoId: delivery.pedidoId,
      entregaId: delivery.id,
      mensaje: text,
    );
  }

  List<Delivery> get activeDeliveries =>
      deliveries.where((d) => d.status.isActive).toList();

  List<Delivery> get historyDeliveries =>
      deliveries.where((d) => d.status.isFinal).toList();

  Delivery? get currentDelivery {
    for (final status in [
      DeliveryStatus.enCamino,
      DeliveryStatus.enTienda,
      DeliveryStatus.aceptado,
      DeliveryStatus.asignado,
    ]) {
      for (final d in deliveries) {
        if (d.status == status) return d;
      }
    }
    return null;
  }

  Delivery? get enCaminoDelivery {
    for (final d in deliveries) {
      if (d.status == DeliveryStatus.enCamino) return d;
    }
    return null;
  }

  /// Obtiene el próximo paso de giro relevante según la posición actual del repartidor.
  ({RouteStep step, int distanceToStepMeters})? getNextNavigationStep(
    LatLng currentPos,
  ) {
    if (activeRouteSteps.isEmpty) return null;
    // Buscar el primer paso (después de 'depart') que aún esté a > 25m o el último ('arrive')
    for (var i = 0; i < activeRouteSteps.length; i++) {
      final step = activeRouteSteps[i];
      if (step.maneuverType == 'depart' && activeRouteSteps.length > 1) {
        continue;
      }
      final dist = haversineMeters(
        currentPos,
        LatLng(step.lat, step.lng),
      ).round();
      if (dist > 25 || i == activeRouteSteps.length - 1) {
        return (step: step, distanceToStepMeters: dist);
      }
    }
    final last = activeRouteSteps.last;
    return (
      step: last,
      distanceToStepMeters: haversineMeters(
        currentPos,
        LatLng(last.lat, last.lng),
      ).round(),
    );
  }

  Future<void> refresh() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      deliveries = await _repository.getDeliveries();
      await _syncGpsState();
      await ensureRoutePreview();
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String> _resolveTrackingBaseUrl() async {
    final tenant = await _tokenStorage.readTenant();
    if (tenant != null && tenant.socketUrl.trim().isNotEmpty) {
      return tenant.socketUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    return _trackingSocket.activeSocketUrl.trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );
  }

  /// Carga la ruta real por calles (OSRM + pasos giro-a-giro) desde tracking_service.
  /// Si tracking_service no responde, intenta OSRM directo como respaldo.
  Future<void> ensureRoutePreview({
    Delivery? targetDelivery,
    bool force = false,
  }) async {
    final current = targetDelivery ?? currentDelivery;
    if (current == null) {
      activeRoutePoints = const [];
      activeRouteSteps = const [];
      activeRouteIsReal = false;
      _loadedPreviewForDeliveryId = null;
      return;
    }
    if (!force &&
        _loadedPreviewForDeliveryId == current.id &&
        activeRouteIsReal &&
        activeRoutePoints.length > 2) {
      return;
    }
    if (_loadingPreview) return;

    final fromLat = lastLocationPoint?.lat ?? current.store.lat;
    final fromLng = lastLocationPoint?.lng ?? current.store.lng;
    if (fromLat == 0 ||
        fromLng == 0 ||
        current.customer.lat == 0 ||
        current.customer.lng == 0) {
      return;
    }

    _loadingPreview = true;
    try {
      bool appliedReal = false;
      try {
        final base = await _resolveTrackingBaseUrl();
        final res = await _routeDio.get<dynamic>(
          '$base/api/routes/preview',
          queryParameters: {
            'fromLat': fromLat,
            'fromLng': fromLng,
            'toLat': current.customer.lat,
            'toLng': current.customer.lng,
          },
        );
        final body = res.data;
        final data = (body is Map && body['data'] is Map)
            ? (body['data'] as Map).cast<String, dynamic>()
            : null;
        final encoded = (data?['encoded_polyline'] ?? '').toString();
        final provider = (data?['provider'] ?? '').toString();
        if (encoded.isNotEmpty) {
          final pts = decodePolyline(encoded);
          final isReal = provider != 'fallback_direct' && pts.length > 2;
          if ((isReal || !activeRouteIsReal) && pts.length >= 2) {
            final rawSteps = (data?['steps'] as List?) ?? const [];
            activeRoutePoints = pts;
            activeRouteIsReal = isReal;
            if (rawSteps.isNotEmpty) {
              activeRouteSteps = rawSteps
                  .whereType<Map>()
                  .map((e) => RouteStep.fromMap(e.cast<String, dynamic>()))
                  .toList();
            }
            activeDistanceMeters = (data?['distancia_metros'] as num?)?.round();
            activeEtaSeconds = (data?['eta_segundos'] as num?)?.round();
            _loadedPreviewForDeliveryId = current.id;
            appliedReal = isReal;
            notifyListeners();
          }
        }
      } catch (e) {
        debugPrint('[DeliveryController] tracking_service preview falló: $e');
      }

      // Respaldo directo a OSRM si tracking_service no respondió o devolvió fallback_direct
      if (!appliedReal && !activeRouteIsReal) {
        final osrmRes = await _routeDio.get<dynamic>(
          'https://router.project-osrm.org/route/v1/driving/$fromLng,$fromLat;${current.customer.lng},${current.customer.lat}?overview=full&geometries=polyline',
        );
        final routes = osrmRes.data is Map ? osrmRes.data['routes'] as List? : null;
        final first = (routes != null && routes.isNotEmpty && routes.first is Map)
            ? (routes.first as Map).cast<String, dynamic>()
            : null;
        final geom = (first?['geometry'] ?? '').toString();
        if (geom.isNotEmpty) {
          final pts = decodePolyline(geom);
          if (pts.length >= 2) {
            activeRoutePoints = pts;
            activeRouteIsReal = pts.length > 2;
            activeDistanceMeters = (first?['distance'] as num?)?.round();
            activeEtaSeconds = (first?['duration'] as num?)?.round();
            _loadedPreviewForDeliveryId = current.id;
            notifyListeners();
          }
        }
      }
    } catch (e) {
      debugPrint('[DeliveryController] Error obteniendo ruta OSRM: $e');
    } finally {
      _loadingPreview = false;
    }
  }

  Future<void> loadMyRides() async {
    try {
      myRides = await _repository.getMyRides();
      notifyListeners();
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  Future<void> setOnline(bool value) async {
    final prev = isOnline;
    isOnline = value;
    notifyListeners();
    try {
      await _repository.setAvailability(value);
    } catch (e) {
      isOnline = prev;
      error = e.toString();
      notifyListeners();
    }
  }

  Delivery? byId(String id) {
    for (final d in deliveries) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<Delivery> advance(String id) async {
    if (isAdvancing) {
      final current = byId(id);
      if (current != null) return current;
    }
    isAdvancing = true;
    notifyListeners();
    try {
      // Asegurar coordenada GPS real antes de iniciar recorrido para calcular la ruta desde la calle actual
      lastLocationPoint ??= await _locationService.getCurrentLocation();
      final updated = await _repository.advanceStatus(
        id,
        lat: lastLocationPoint?.lat,
        lng: lastLocationPoint?.lng,
      );
      _syncedRouteToGps = lastLocationPoint != null;
      _upsert(updated);
      await _syncGpsState();
      await ensureRoutePreview(targetDelivery: updated, force: true);
      return updated;
    } finally {
      isAdvancing = false;
      notifyListeners();
    }
  }

  Future<Delivery> reportException(
    String id,
    String estado,
    String motivo,
  ) async {
    final updated = await _repository.reportException(
      id: id,
      estado: estado,
      motivo: motivo,
      lat: lastLocationPoint?.lat,
      lng: lastLocationPoint?.lng,
    );
    _upsert(updated);
    await _syncGpsState();
    return updated;
  }

  Future<Delivery> confirm(String id, String pin) async {
    final updated = await _repository.confirmDelivery(
      id: id,
      pin: pin,
      lat: lastLocationPoint?.lat,
      lng: lastLocationPoint?.lng,
    );
    _upsert(updated);
    activeRoutePoints = const [];
    activeRouteSteps = const [];
    activeRouteIsReal = false;
    _loadedPreviewForDeliveryId = null;
    await _syncGpsState();
    await loadMyRides();
    return updated;
  }

  Future<void> _syncGpsState() async {
    // Unir salas de pedido para cualquier entrega en 'en_tienda' o 'en_camino' (habilita chat temprano)
    for (final d in deliveries) {
      if (canChat(d) && d.pedidoId.isNotEmpty) {
        _trackingSocket.joinOrderRoom(pedidoId: d.pedidoId);
      }
    }

    final active = enCaminoDelivery;
    if (active != null && !isTrackingActive) {
      try {
        await _locationService.startTracking();
        if (active.pedidoId.isNotEmpty) {
          _trackingSocket.joinOrderRoom(pedidoId: active.pedidoId);
        }
        isTrackingActive = true;
      } catch (e) {
        debugPrint('[DeliveryController] Error iniciando GPS: $e');
      }
    } else if (active == null && isTrackingActive) {
      await _locationService.stopTracking();
      isTrackingActive = false;
    }
  }

  void _onChatHistory(({String pedidoId, List<DeliveryChatMessage> messages}) ev) {
    _chatByPedidoId[ev.pedidoId] = List<DeliveryChatMessage>.from(ev.messages);
    notifyListeners();
  }

  void _onChatMessage(DeliveryChatMessage msg) {
    final list = _chatByPedidoId.putIfAbsent(msg.pedidoId, () => []);
    final alreadyExists = list.any(
      (m) => m.id.isNotEmpty && m.id == msg.id,
    );
    if (alreadyExists) return;
    list.add(msg);
    if (!msg.isFromDriver && _openChatPedidoId != msg.pedidoId) {
      _unreadByPedidoId[msg.pedidoId] = (_unreadByPedidoId[msg.pedidoId] ?? 0) + 1;
    }
    notifyListeners();
  }

  void _onRouteUpdate(RouteUpdateEvent event) {
    if (event.encodedPolyline.isEmpty) return;
    final pts = decodePolyline(event.encodedPolyline);
    if (pts.length < 2) return;
    final incomingIsReal = event.provider != 'fallback_direct' && pts.length > 2;
    // Blindaje: nunca reemplazar una ruta real (> 2 puntos) por fallback de 2 puntos
    if (!incomingIsReal && activeRouteIsReal) return;
    activeRoutePoints = pts;
    activeRouteIsReal = incomingIsReal;
    if (event.steps.isNotEmpty) {
      activeRouteSteps = event.steps;
    }
    activeDistanceMeters = event.distanceMeters;
    activeEtaSeconds = event.etaSeconds;
    notifyListeners();
  }

  void _onLocationPoint(LocationPoint pt) {
    lastLocationPoint = pt;
    final active = enCaminoDelivery;
    if (active != null) {
      _trackingSocket.sendLocation(
        TrackingLocation(
          entregaId: active.id,
          pedidoId: active.pedidoId,
          lat: pt.lat,
          lng: pt.lng,
          destinoLat: active.customer.lat,
          destinoLng: active.customer.lng,
          rumbo: pt.heading,
          velocidad: pt.speed,
          precision: pt.accuracy,
          timestamp: pt.timestamp,
        ),
      );
      if (!_syncedRouteToGps &&
          (activeRoutePoints.isEmpty ||
              haversineMeters(LatLng(pt.lat, pt.lng), activeRoutePoints.first) >
                  45)) {
        _syncedRouteToGps = true;
        unawaited(ensureRoutePreview(targetDelivery: active, force: true));
      }
    }
    notifyListeners();
  }

  void _upsert(Delivery delivery) {
    final idx = deliveries.indexWhere((d) => d.id == delivery.id);
    if (idx >= 0) {
      deliveries[idx] = delivery;
    } else {
      deliveries = [delivery, ...deliveries];
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _locSub?.cancel();
    _routeSub?.cancel();
    _chatSub?.cancel();
    _chatHistSub?.cancel();
    super.dispose();
  }
}
