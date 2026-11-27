import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_env.dart';
import '../../../core/network/token_storage.dart';
import '../domain/tracking_models.dart';

abstract class TrackingSocketService {
  Stream<TrackingLocation> get locationUpdates;
  Stream<RouteUpdateEvent> get routeUpdates;
  Stream<DeliveryStatusEvent> get statusUpdates;
  Stream<DeliveryChatMessage> get chatMessages;
  Stream<({String pedidoId, List<DeliveryChatMessage> messages})> get chatHistories;
  Stream<String> get revokedEvents;
  String get activeSocketUrl;
  Future<void> connect({String? overrideSocketUrl});
  Future<void> disconnect();
  void joinOrderRoom({required String pedidoId});
  void sendLocation(TrackingLocation location);
  Future<String?> sendChatMessage({
    required String pedidoId,
    required String entregaId,
    required String mensaje,
  });
}

class NoopTrackingSocketService implements TrackingSocketService {
  final _locationCtrl = StreamController<TrackingLocation>.broadcast();
  final _routeCtrl = StreamController<RouteUpdateEvent>.broadcast();
  final _statusCtrl = StreamController<DeliveryStatusEvent>.broadcast();
  final _chatCtrl = StreamController<DeliveryChatMessage>.broadcast();
  final _chatHistoryCtrl =
      StreamController<({String pedidoId, List<DeliveryChatMessage> messages})>.broadcast();
  final _revokedCtrl = StreamController<String>.broadcast();

  @override
  Stream<TrackingLocation> get locationUpdates => _locationCtrl.stream;
  @override
  Stream<RouteUpdateEvent> get routeUpdates => _routeCtrl.stream;
  @override
  Stream<DeliveryStatusEvent> get statusUpdates => _statusCtrl.stream;
  @override
  Stream<DeliveryChatMessage> get chatMessages => _chatCtrl.stream;
  @override
  Stream<({String pedidoId, List<DeliveryChatMessage> messages})> get chatHistories =>
      _chatHistoryCtrl.stream;
  @override
  Stream<String> get revokedEvents => _revokedCtrl.stream;
  @override
  String get activeSocketUrl => AppEnv.socketBaseUrl;
  @override
  Future<void> connect({String? overrideSocketUrl}) async {}
  @override
  Future<void> disconnect() async {}
  @override
  void joinOrderRoom({required String pedidoId}) {}
  @override
  void sendLocation(TrackingLocation location) {}
  @override
  Future<String?> sendChatMessage({
    required String pedidoId,
    required String entregaId,
    required String mensaje,
  }) async => null;
}

class SocketIoTrackingService implements TrackingSocketService {
  SocketIoTrackingService({required TokenStorage tokenStorage})
      : _tokenStorage = tokenStorage;

  final TokenStorage _tokenStorage;
  io.Socket? _socket;
  String _activeSocketUrl = AppEnv.socketBaseUrl;
  final Set<String> _joinedPedidos = {};

  final _locationCtrl = StreamController<TrackingLocation>.broadcast();
  final _routeCtrl = StreamController<RouteUpdateEvent>.broadcast();
  final _statusCtrl = StreamController<DeliveryStatusEvent>.broadcast();
  final _chatCtrl = StreamController<DeliveryChatMessage>.broadcast();
  final _chatHistoryCtrl =
      StreamController<({String pedidoId, List<DeliveryChatMessage> messages})>.broadcast();
  final _revokedCtrl = StreamController<String>.broadcast();

  @override
  Stream<TrackingLocation> get locationUpdates => _locationCtrl.stream;
  @override
  Stream<RouteUpdateEvent> get routeUpdates => _routeCtrl.stream;
  @override
  Stream<DeliveryStatusEvent> get statusUpdates => _statusCtrl.stream;
  @override
  Stream<DeliveryChatMessage> get chatMessages => _chatCtrl.stream;
  @override
  Stream<({String pedidoId, List<DeliveryChatMessage> messages})> get chatHistories =>
      _chatHistoryCtrl.stream;
  @override
  Stream<String> get revokedEvents => _revokedCtrl.stream;
  @override
  String get activeSocketUrl => _activeSocketUrl;

  @override
  Future<void> connect({String? overrideSocketUrl}) async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) return;

    final url = (overrideSocketUrl != null && overrideSocketUrl.trim().isNotEmpty)
        ? overrideSocketUrl.trim()
        : AppEnv.socketBaseUrl;
    _activeSocketUrl = url;

    _socket?.dispose();
    _socket = io.io(
      url,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .disableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .build(),
    );

    _socket!.onConnect((_) {
      for (final pid in _joinedPedidos) {
        _emitJoin(pid);
      }
    });

    _socket!.on('ubicacion_actualizada', (data) {
      if (data is Map) {
        _locationCtrl.add(TrackingLocation.fromMap(data.cast<String, dynamic>()));
      }
    });

    _socket!.on('ruta_actualizada', (data) {
      if (data is Map) {
        _routeCtrl.add(RouteUpdateEvent.fromMap(data.cast<String, dynamic>()));
      }
    });

    _socket!.on('estado_entrega_actualizado', (data) {
      if (data is Map) {
        _statusCtrl.add(DeliveryStatusEvent.fromMap(data.cast<String, dynamic>()));
      }
    });

    _socket!.on('historial_chat', (data) {
      if (data is Map) {
        final pid = (data['pedido_id'] ?? '').toString();
        final rawList = (data['mensajes'] as List?) ?? const [];
        final parsed = rawList
            .whereType<Map>()
            .map((e) => DeliveryChatMessage.fromMap(e.cast<String, dynamic>()))
            .toList();
        if (pid.isNotEmpty) {
          _chatHistoryCtrl.add((pedidoId: pid, messages: parsed));
        }
      }
    });

    _socket!.on('nuevo_mensaje_chat', (data) {
      if (data is Map) {
        _chatCtrl.add(DeliveryChatMessage.fromMap(data.cast<String, dynamic>()));
      }
    });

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
    _joinedPedidos.clear();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void _emitJoin(String pedidoId) {
    _socket?.emitWithAck(
      'unirse_sala_pedido',
      {'pedido_id': pedidoId},
      ack: (resp) {
        if (resp is Map) {
          if (resp['ruta'] is Map) {
            _routeCtrl.add(
              RouteUpdateEvent.fromMap((resp['ruta'] as Map).cast<String, dynamic>()),
            );
          }
          if (resp['mensajes'] is List) {
            final parsed = (resp['mensajes'] as List)
                .whereType<Map>()
                .map((e) => DeliveryChatMessage.fromMap(e.cast<String, dynamic>()))
                .toList();
            _chatHistoryCtrl.add((pedidoId: pedidoId, messages: parsed));
          }
        }
      },
    );
  }

  @override
  void joinOrderRoom({required String pedidoId}) {
    if (pedidoId.isEmpty) return;
    _joinedPedidos.add(pedidoId);
    if (_socket?.connected == true) {
      _emitJoin(pedidoId);
    }
  }

  @override
  void sendLocation(TrackingLocation location) {
    _socket?.emit('enviar_ubicacion', location.toSocketPayload());
  }

  @override
  Future<String?> sendChatMessage({
    required String pedidoId,
    required String entregaId,
    required String mensaje,
  }) async {
    final socket = _socket;
    if (socket == null || !socket.connected) {
      return 'Sin conexión en tiempo real. Verifica tu internet e intenta de nuevo.';
    }
    final completer = Completer<String?>();
    final timer = Timer(const Duration(seconds: 7), () {
      if (!completer.isCompleted) {
        completer.complete('El servidor tardó en confirmar el mensaje.');
      }
    });

    socket.emitWithAck(
      'enviar_mensaje_chat',
      {
        'pedido_id': int.tryParse(pedidoId) ?? pedidoId,
        'entrega_id': int.tryParse(entregaId) ?? entregaId,
        'mensaje': mensaje.trim(),
      },
      ack: (resp) {
        timer.cancel();
        if (completer.isCompleted) return;
        if (resp is Map && resp['ok'] == true) {
          if (resp['mensaje'] is Map) {
            _chatCtrl.add(
              DeliveryChatMessage.fromMap((resp['mensaje'] as Map).cast<String, dynamic>()),
            );
          }
          completer.complete(null);
        } else {
          final err = (resp is Map ? resp['error'] : null)?.toString() ??
              'No se pudo enviar el mensaje.';
          completer.complete(err);
        }
      },
    );
    return completer.future;
  }
}
