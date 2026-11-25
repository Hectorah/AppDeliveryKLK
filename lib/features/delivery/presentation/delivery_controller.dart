import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../tracking/data/location_service.dart';
import '../../tracking/data/tracking_socket_service.dart';
import '../../tracking/domain/tracking_models.dart';
import '../domain/delivery.dart';
import '../domain/delivery_repository.dart';
import '../domain/delivery_status.dart';

class DeliveryController extends ChangeNotifier {
  DeliveryController(
    this._repository, {
    required LocationService locationService,
    required TrackingSocketService trackingSocket,
  })  : _locationService = locationService,
        _trackingSocket = trackingSocket {
    _locSub = _locationService.stream.listen(_onLocationPoint);
  }

  final DeliveryRepository _repository;
  final LocationService _locationService;
  final TrackingSocketService _trackingSocket;
  StreamSubscription<LocationPoint>? _locSub;

  bool isOnline = true;
  bool isLoading = false;
  bool isTrackingActive = false;
  String? error;
  List<Delivery> deliveries = [];
  MyRidesSummary? myRides;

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

  Future<void> refresh() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      deliveries = await _repository.getDeliveries();
      await _syncGpsState();
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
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
    final updated = await _repository.advanceStatus(id);
    _upsert(updated);
    await _syncGpsState();
    return updated;
  }

  Future<Delivery> reportException(String id, String estado, String motivo) async {
    final updated = await _repository.reportException(
      id: id,
      estado: estado,
      motivo: motivo,
    );
    _upsert(updated);
    await _syncGpsState();
    return updated;
  }

  Future<Delivery> confirm(String id, String pin) async {
    final updated = await _repository.confirmDelivery(id: id, pin: pin);
    _upsert(updated);
    // Detener rastreo GPS inmediatamente al confirmar la entrega
    await _syncGpsState();
    await loadMyRides();
    return updated;
  }

  Future<void> _syncGpsState() async {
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

  void _onLocationPoint(LocationPoint pt) {
    final active = enCaminoDelivery;
    if (active == null) return;
    _trackingSocket.sendLocation(
      TrackingLocation(
        entregaId: active.id,
        pedidoId: active.pedidoId,
        lat: pt.lat,
        lng: pt.lng,
        rumbo: pt.heading,
        velocidad: pt.speed,
        precision: pt.accuracy,
        timestamp: pt.timestamp,
      ),
    );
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
    super.dispose();
  }
}
