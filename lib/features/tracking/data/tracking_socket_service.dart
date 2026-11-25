import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_env.dart';
import '../../../core/network/token_storage.dart';
import '../domain/tracking_models.dart';

abstract class TrackingSocketService {
  Stream<TrackingLocation> get locationUpdates;
  Stream<DeliveryStatusEvent> get statusUpdates;
  Stream<String> get revokedEvents;
  Future<void> connect({String? overrideSocketUrl});
  Future<void> disconnect();
  void joinOrderRoom({required String pedidoId});
  void sendLocation(TrackingLocation location);
}

class NoopTrackingSocketService implements TrackingSocketService {
  final _locationCtrl = StreamController<TrackingLocation>.broadcast();
  final _statusCtrl = StreamController<DeliveryStatusEvent>.broadcast();
  final _revokedCtrl = StreamController<String>.broadcast();

  @override
  Stream<TrackingLocation> get locationUpdates => _locationCtrl.stream;
  @override
  Stream<DeliveryStatusEvent> get statusUpdates => _statusCtrl.stream;
  @override
  Stream<String> get revokedEvents => _revokedCtrl.stream;
  @override
  Future<void> connect({String? overrideSocketUrl}) async {}
  @override
  Future<void> disconnect() async {}
  @override
  void joinOrderRoom({required String pedidoId}) {}
  @override
  void sendLocation(TrackingLocation location) {}
}

class SocketIoTrackingService implements TrackingSocketService {
  SocketIoTrackingService({required TokenStorage tokenStorage})
      : _tokenStorage = tokenStorage;

  final TokenStorage _tokenStorage;
  io.Socket? _socket;
  final _locationCtrl = StreamController<TrackingLocation>.broadcast();
  final _statusCtrl = StreamController<DeliveryStatusEvent>.broadcast();
  final _revokedCtrl = StreamController<String>.broadcast();

  @override
  Stream<TrackingLocation> get locationUpdates => _locationCtrl.stream;
  @override
  Stream<DeliveryStatusEvent> get statusUpdates => _statusCtrl.stream;
  @override
  Stream<String> get revokedEvents => _revokedCtrl.stream;

  @override
  Future<void> connect({String? overrideSocketUrl}) async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) return;

    final url = (overrideSocketUrl != null && overrideSocketUrl.trim().isNotEmpty)
        ? overrideSocketUrl.trim()
        : AppEnv.socketBaseUrl;

    _socket?.dispose();
    _socket = io.io(
      url,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .build(),
    );

    _socket!.on('ubicacion_actualizada', (data) {
      if (data is Map) {
        _locationCtrl.add(TrackingLocation.fromMap(data.cast<String, dynamic>()));
      }
    });

    _socket!.on('estado_entrega_actualizado', (data) {
      if (data is Map) {
        _statusCtrl.add(DeliveryStatusEvent.fromMap(data.cast<String, dynamic>()));
      }
    });

    // Corte en vivo: expulsión inmediata al ser desactivado desde Panel Admin
    _socket!.on('sesion_revocada', (data) {
      String msg = 'Tu cuenta ha sido desactivada por el administrador.';
      if (data is Map && data['mensaje'] is String) {
        msg = data['mensaje'] as String;
      }
      _revokedCtrl.add(msg);
    });

    _socket!.connect();
  }

  @override
  Future<void> disconnect() async {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  @override
  void joinOrderRoom({required String pedidoId}) {
    _socket?.emit('unirse_sala_pedido', {'pedido_id': pedidoId});
  }

  @override
  void sendLocation(TrackingLocation location) {
    _socket?.emit('enviar_ubicacion', location.toSocketPayload());
  }
}
