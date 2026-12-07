import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../tracking/domain/tracking_models.dart';
import '../domain/delivery.dart';
import '../domain/delivery_status.dart';
import 'delivery_controller.dart';
import 'widgets/delivery_chat_sheet.dart';
import 'widgets/ridery_driver_map_widgets.dart';
import 'widgets/status_chip.dart';

/// Navegación integrada tipo Ridery Driver:
/// - Mapa ocupando ~82% de la pantalla con DraggableScrollableSheet compacto
/// - Ruta real por calles (OSRM) en azul eléctrico #2962FF con efecto "ruta restante"
/// - Banner superior Turn-by-Turn (próximo giro + distancia + ETA) sin salir de la app
/// - Modo Seguimiento GPS (cámara sigue la moto a zoom urbano 17.0) + botón Ver ruta completa
/// - Google Maps / Waze disponible como opción secundaria + Llamar/WhatsApp al cliente
class ActiveMapScreen extends StatefulWidget {
  const ActiveMapScreen({super.key});

  @override
  State<ActiveMapScreen> createState() => _ActiveMapScreenState();
}

class _ActiveMapScreenState extends State<ActiveMapScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey _mapKey = GlobalKey();
  final MapController _mapController = MapController();
  late final AnimationController _animCtrl;
  StreamSubscription<CompassEvent>? _compassSub;

  LatLng? _prevPos;
  LatLng? _targetPos;
  LatLng? _currentPos;
  LatLng? _latestDriverPos;
  double? _latestSpeedKmh;
  double? _lastCompassHeading;
  double _prevHeading = 0;
  double _targetHeading = 0;
  double _currentHeading = 0;

  bool _followDriverMode = true;
  bool _initialFitDone = false;
  bool _advancingAction = false;
  DeliveryStatus? _lastStatus;
  List<LatLng> _latestRemaining = const [];

  @override
  void initState() {
    super.initState();
    _animCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2200),
        )..addListener(() {
          if (_prevPos == null || _targetPos == null) return;
          final t = Curves.easeOutCubic.transform(_animCtrl.value);
          final nextPos = LatLng(
            _prevPos!.latitude +
                (_targetPos!.latitude - _prevPos!.latitude) * t,
            _prevPos!.longitude +
                (_targetPos!.longitude - _prevPos!.longitude) * t,
          );
          final nextHeading = interpolateShortestAngle(
            _prevHeading,
            _targetHeading,
            t,
          );
          setState(() {
            _currentPos = nextPos;
            _currentHeading = nextHeading;
          });

          // Navegación en 3ra persona: cámara adelantada mirando rumbo al destino
          if (_followDriverMode && mounted) {
            _moveThirdPersonCamera(nextPos, nextHeading);
          }
        });

    _startCompassListener();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DeliveryController>().ensureRoutePreview(force: true);
    });
  }

  void _startCompassListener() {
    try {
      _compassSub = FlutterCompass.events?.listen(
        (event) {
          final raw = event.heading;
          if (!mounted || raw == null || raw.isNaN) return;
          final deg = (raw + 360) % 360;
          _lastCompassHeading = deg;

          // Si está detenido o moviéndose despacio, la brújula gira el mapa 3D en 360°
          if ((_latestSpeedKmh ?? 0) >= 12.0) return;

          var diff = ((deg - _currentHeading + 540) % 360) - 180;
          if (diff < -180) diff += 360;
          if (diff.abs() < 2.5) return;

          final smoothHeading = interpolateShortestAngle(_currentHeading, deg, 0.45);
          if (!_animCtrl.isAnimating) {
            setState(() => _currentHeading = smoothHeading);
            if (_followDriverMode && _latestDriverPos != null) {
              _moveThirdPersonCamera(_latestDriverPos!, smoothHeading);
            }
          } else {
            _targetHeading = deg;
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Dispositivo o plataforma sin sensor de brújula
    }
  }

  void _moveThirdPersonCamera(LatLng driverPos, double heading) {
    try {
      final zoom = math.max(_mapController.camera.zoom, 17.6).clamp(17.2, 18.2);
      final lookAhead = offsetPointAhead(driverPos, heading, 55);
      _mapController.moveAndRotate(lookAhead, zoom.toDouble(), -heading);
    } catch (_) {}
  }

  double _resolveNavigationHeading(
    LatLng from,
    LatLng? prevPos,
    double? gpsHeading,
    List<LatLng> route,
  ) {
    if ((_latestSpeedKmh ?? 0) < 12.0 && _lastCompassHeading != null) {
      return _lastCompassHeading!;
    }
    if (gpsHeading != null && gpsHeading > 0) return gpsHeading;
    if (prevPos != null && haversineMeters(prevPos, from) > 3) {
      return calculateBearing(prevPos, from);
    }
    if (_lastCompassHeading != null) return _lastCompassHeading!;
    // Si la moto está detenida o recién inicia, alinea hacia el siguiente tramo de la ruta
    for (final pt in route) {
      if (haversineMeters(from, pt) > 12) {
        return calculateBearing(from, pt);
      }
    }
    return _currentHeading;
  }

  void _syncTarget(
    LatLng next,
    double? gpsHeading,
    List<LatLng> route,
    bool isEnCamino,
  ) {
    final prev = _currentPos ?? next;
    final movedMeters = _targetPos != null
        ? haversineMeters(_targetPos!, next)
        : 999.0;
    final heading = _resolveNavigationHeading(next, prev, gpsHeading, route);

    if (movedMeters < 1.2) {
      if (_followDriverMode && (heading - _currentHeading).abs() > 6) {
        _currentHeading = heading;
        _moveThirdPersonCamera(prev, heading);
      }
      return;
    }
    _prevPos = prev;
    _targetPos = next;
    _prevHeading = _currentHeading;
    _targetHeading = heading;
    _animCtrl.forward(from: 0);
  }

  void _fitFullRoute(LatLng driver, LatLng customer, List<LatLng> route) {
    final pts = <LatLng>[driver, customer, ...route];
    if (pts.length < 2) return;
    setState(() => _followDriverMode = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _mapController.rotate(0);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(pts),
            padding: const EdgeInsets.fromLTRB(40, 120, 40, 180),
            maxZoom: 17.0,
          ),
        );
      } catch (_) {}
    });
  }

  void _focusOnDriver(LatLng driver) {
    final heading = _resolveNavigationHeading(
      driver,
      null,
      null,
      _latestRemaining,
    );
    setState(() {
      _followDriverMode = true;
      _currentHeading = heading;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _moveThirdPersonCamera(driver, heading);
    });
  }

  Future<void> _openExternalNavigation(Delivery d) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${d.customer.lat},${d.customer.lng}&travelmode=driving',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _callCustomer(String phone) async {
    if (phone.trim().isEmpty) return;
    await launchUrl(buildTelUri(phone), mode: LaunchMode.externalApplication);
  }

  Future<void> _whatsappCustomer(Delivery d) async {
    if (d.customer.phone.trim().isEmpty) return;
    final msg =
        'Hola ${d.customer.name}, soy tu repartidor de KLK Delivery con el pedido ${d.orderCode}. ¡Ya voy en camino!';
    await launchUrl(
      buildWhatsappUri(d.customer.phone, msg),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _handlePrimaryAction(Delivery delivery) async {
    if (_advancingAction) return;
    if (delivery.status == DeliveryStatus.enCamino) {
      context.go('/delivery/${delivery.id}/confirm');
      return;
    }
    setState(() => _advancingAction = true);
    try {
      await context.read<DeliveryController>().advance(delivery.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('StateError: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _advancingAction = false);
    }
  }

  IconData _maneuverIcon(RouteStep step) {
    if (step.maneuverType == 'arrive') return Icons.flag_rounded;
    if (step.maneuverType == 'roundabout' || step.maneuverType == 'rotary') {
      return Icons.roundabout_right_rounded;
    }
    switch (step.maneuverModifier) {
      case 'right':
      case 'sharp right':
        return Icons.turn_right_rounded;
      case 'slight right':
        return Icons.turn_slight_right_rounded;
      case 'left':
      case 'sharp left':
        return Icons.turn_left_rounded;
      case 'slight left':
        return Icons.turn_slight_left_rounded;
      case 'uturn':
        return Icons.u_turn_left_rounded;
      default:
        return Icons.straight_rounded;
    }
  }

  String _formatStepDistance(int meters) {
    if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(1)} km';
    if (meters < 20) return 'Ahora';
    return '$meters m';
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DeliveryController>();
    final delivery = controller.currentDelivery;

    if (delivery == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined, size: 56, color: AppColors.muted),
              const SizedBox(height: 12),
              Text(
                'No hay ruta activa',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Cuando aceptes una entrega, verás aquí la navegación en vivo paso a paso.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final livePt = controller.lastLocationPoint;
    final rawDriver = livePt != null
        ? LatLng(livePt.lat, livePt.lng)
        : LatLng(delivery.store.lat, delivery.store.lng);
    final customer = LatLng(delivery.customer.lat, delivery.customer.lng);

    final driver = _currentPos ?? rawDriver;
    _latestDriverPos = driver;
    _latestSpeedKmh = livePt?.speed;
    final fullRoute = controller.activeRoutePoints;
    final remaining = fullRoute.length >= 2
        ? trimRemainingPolyline(driver, fullRoute)
        : [driver, customer];
    _latestRemaining = remaining;
    final isEnCamino = delivery.status == DeliveryStatus.enCamino;
    final justStartedRoute =
        isEnCamino && _lastStatus != null && _lastStatus != DeliveryStatus.enCamino;
    _lastStatus = delivery.status;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncTarget(rawDriver, livePt?.heading, remaining, isEnCamino);
      if (controller.activeRoutePoints.length <= 2 || !controller.activeRouteIsReal) {
        controller.ensureRoutePreview();
      }
      if (justStartedRoute) {
        _focusOnDriver(driver);
      }
    });

    if (!_initialFitDone && fullRoute.length >= 2) {
      _initialFitDone = true;
      if (isEnCamino) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusOnDriver(driver);
        });
      } else {
        _fitFullRoute(driver, customer, remaining);
      }
    }

    final isThirdPersonNav = _followDriverMode && (isEnCamino || delivery.status == DeliveryStatus.enTienda);

    final distMeters =
        controller.activeDistanceMeters ??
        haversineMeters(driver, customer).round();
    final distKm = distMeters / 1000.0;
    final etaMin = math.max(
      1,
      ((controller.activeEtaSeconds ?? (distMeters / 6.94).round()) / 60)
          .round(),
    );
    final nextNav = controller.getNextNavigationStep(driver);
    final isBusy = _advancingAction || controller.isAdvancing;
    final actionLabel = delivery.status == DeliveryStatus.enCamino
        ? 'Ingresar PIN (2 dígitos)'
        : (delivery.status.nextActionLabel ?? 'Ver detalle');

    return Stack(
      children: [
        // 1. Mapa MapTiler Dark con inclinación 3D en 3ra persona (estructura estable sin desmontar FlutterMap)
        Positioned.fill(
          child: ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: isThirdPersonNav ? 1.0 : 0.0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, tilt, child) {
                final matrix = Matrix4.identity();
                if (tilt > 0.001) {
                  matrix
                    ..setEntry(3, 2, 0.00075 * tilt)
                    ..rotateX(-0.28 * tilt)
                    ..scaleByDouble(
                      1.0 + 0.18 * tilt,
                      1.0 + 0.18 * tilt,
                      1.0,
                      1.0,
                    );
                }
                return Transform(
                  alignment: const Alignment(0, 0.45),
                  transform: matrix,
                  child: child,
                );
              },
              child: FlutterMap(
                key: _mapKey,
                mapController: _mapController,
                options: MapOptions(
                  backgroundColor: kRideryMapBg,
                  initialCenter: driver,
                  initialZoom: isThirdPersonNav ? 17.6 : 16.0,
                  minZoom: 3.0,
                  maxZoom: 19.5,
                  onPositionChanged: (_, hasGesture) {
                    if (hasGesture && _followDriverMode) {
                      setState(() => _followDriverMode = false);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: kRideryDarkTileUrl,
                    userAgentPackageName: 'com.klk.klk_delivery',
                    minZoom: 3,
                    maxZoom: 19.5,
                    maxNativeZoom: 19,
                    keepBuffer: 5,
                    panBuffer: 2,
                    evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  ),
                  PolylineLayer(polylines: buildRideryPolylines(remaining)),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: customer,
                        width: 30,
                        height: 30,
                        child: const DestinationPinMarker(),
                      ),
                      Marker(
                        point: customer,
                        width: 200,
                        height: 46,
                        rotate: true,
                        alignment: const Alignment(0, -2.1),
                        child: RideryEtaCalloutMarker(
                          etaMinutes: etaMin,
                          label: 'Destino',
                          subtitle: delivery.customer.name,
                        ),
                      ),
                      Marker(
                        point: driver,
                        width: 54,
                        height: 54,
                        child: TopDownMotoMarker(headingDegrees: _currentHeading),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),

        // 2. Barra superior de Navegación Turn-by-Turn estilo Ridery / Waze (bajo status bar)
        Positioned(
          top: MediaQuery.paddingOf(context).top + 10,
          left: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: kRouteElectricBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    nextNav != null
                        ? _maneuverIcon(nextNav.step)
                        : Icons.navigation_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nextNav != null
                            ? nextNav.step.instruction
                            : 'Ruta hacia ${delivery.customer.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${nextNav != null ? 'En ${_formatStepDistance(nextNav.distanceToStepMeters)} · ' : ''}Llega en $etaMin min (${distKm.toStringAsFixed(1)} km)',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 3. Controles flotantes de cámara y acceso rápido a Chat (estilo Ridery)
        Positioned(
          right: 12,
          bottom: MediaQuery.sizeOf(context).height * 0.22,
          child: Column(
            children: [
              if (controller.canChat(delivery)) ...[
                DeliveryChatButton(delivery: delivery, compact: true),
                const SizedBox(height: 8),
              ],
              FloatingActionButton.small(
                heroTag: 'driver_follow_gps',
                backgroundColor: _followDriverMode
                    ? kRouteElectricBlue
                    : kRiderySurfaceDark,
                foregroundColor: Colors.white,
                shape: const CircleBorder(),
                tooltip: 'Seguir mi ubicación',
                onPressed: () => _focusOnDriver(driver),
                child: const Icon(Icons.my_location_rounded),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'driver_fit_route',
                backgroundColor: kRiderySurfaceDark,
                foregroundColor: Colors.white,
                shape: const CircleBorder(),
                tooltip: 'Ver ruta completa',
                onPressed: () => _fitFullRoute(driver, customer, remaining),
                child: const Icon(Icons.zoom_out_map_rounded),
              ),
            ],
          ),
        ),

        // 4. Panel inferior deslizable compacto (deja ~82% de pantalla para el mapa)
        DraggableScrollableSheet(
          initialChildSize: 0.21,
          minChildSize: 0.17,
          maxChildSize: 0.48,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 18,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).dividerColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${delivery.orderCode} · ${delivery.customer.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            delivery.customer.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusChip(status: delivery.status),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kRouteElectricBlue,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isBusy
                        ? null
                        : () => _handlePrimaryAction(delivery),
                    child: isBusy
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('Actualizando estado...'),
                            ],
                          )
                        : Text(actionLabel),
                  ),
                ),
                const SizedBox(height: 12),
                if (controller.canChat(delivery)) ...[
                  SizedBox(
                    width: double.infinity,
                    child: DeliveryChatButton(delivery: delivery),
                  ),
                  const SizedBox(height: 10),
                ],
                // Opciones secundarias visibles al deslizar el sheet hacia arriba
                Row(
                  children: [
                    if (delivery.customer.phone.isNotEmpty) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _callCustomer(delivery.customer.phone),
                          icon: const Icon(Icons.call_rounded, size: 17),
                          label: const Text('Llamar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _whatsappCustomer(delivery),
                          icon: const Icon(Icons.chat_rounded, size: 17),
                          label: const Text('WhatsApp'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openExternalNavigation(delivery),
                        icon: const Icon(Icons.navigation_outlined, size: 17),
                        label: const Text('Google Maps / Waze'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => context.go('/delivery/${delivery.id}'),
                        icon: const Icon(Icons.receipt_long_outlined, size: 17),
                        label: const Text('Ver detalle'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
