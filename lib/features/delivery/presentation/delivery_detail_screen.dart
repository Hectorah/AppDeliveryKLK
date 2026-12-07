import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/delivery.dart';
import '../domain/delivery_status.dart';
import 'delivery_controller.dart';
import 'widgets/delivery_chat_sheet.dart';
import 'widgets/ridery_driver_map_widgets.dart';
import 'widgets/status_chip.dart';

class DeliveryDetailScreen extends StatelessWidget {
  const DeliveryDetailScreen({super.key, required this.deliveryId});
  final String deliveryId;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DeliveryController>();
    final delivery = controller.byId(deliveryId);
    if (delivery == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Entrega no encontrada')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(delivery.orderCode)),
      bottomNavigationBar: _ActionBar(delivery: delivery),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _MapPreview(delivery: delivery),
          const SizedBox(height: 16),
          Row(
            children: [
              StatusChip(status: delivery.status),
              const Spacer(),
              if (delivery.zone.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Text(
                    delivery.zone,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Cliente',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(Icons.person_outline_rounded, delivery.customer.name),
                _line(Icons.phone_outlined, delivery.customer.phone),
                _line(Icons.place_outlined, delivery.customer.address),
                if (delivery.customer.reference.isNotEmpty)
                  _line(
                    Icons.info_outline_rounded,
                    delivery.customer.reference,
                  ),
                if (controller.canChat(delivery)) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: DeliveryChatButton(delivery: delivery),
                  ),
                ],
                if (delivery.customer.phone.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => launchUrl(
                            buildTelUri(delivery.customer.phone),
                            mode: LaunchMode.externalApplication,
                          ),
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
                          onPressed: () => launchUrl(
                            buildWhatsappUri(
                              delivery.customer.phone,
                              'Hola ${delivery.customer.name}, soy tu repartidor de KLK Delivery con el pedido ${delivery.orderCode}.',
                            ),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.chat_rounded, size: 17),
                          label: const Text('WhatsApp'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Tienda / retiro',
            child: _line(
              Icons.storefront_outlined,
              '${delivery.store.name}\n${delivery.store.address}',
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Artículos del pedido (ya pagado en ecommerce)',
            child: Column(
              children: delivery.items
                  .map(
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(i.name)),
                          Text(
                            'x${i.qty}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Estado del flujo',
            child: _StatusTimeline(current: delivery.status),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _openMaps(delivery),
            icon: const Icon(Icons.navigation_outlined),
            label: const Text('Abrir en Google Maps / Waze'),
          ),
          if (delivery.status.isActive) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => _reportIncident(context, delivery),
              icon: const Icon(
                Icons.report_problem_outlined,
                color: AppColors.danger,
              ),
              label: const Text(
                'Reportar entrega fallida o cancelada',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _reportIncident(
    BuildContext context,
    Delivery delivery,
  ) async {
    final motivoCtrl = TextEditingController();
    final estado = delivery.status == DeliveryStatus.enCamino
        ? 'fallido'
        : 'cancelado';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          estado == 'fallido'
              ? 'Reportar entrega fallida'
              : 'Cancelar asignación',
        ),
        content: TextField(
          controller: motivoCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motivo obligatorio',
            hintText: 'Ej. Cliente no responde en la dirección indicada...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final motivo = motivoCtrl.text.trim();
    if (motivo.isEmpty) return;
    try {
      await context.read<DeliveryController>().reportException(
        delivery.id,
        estado,
        motivo,
      );
      if (context.mounted) context.go('/');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  static Widget _line(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  static Future<void> _openMaps(Delivery delivery) async {
    final lat = delivery.customer.lat;
    final lng = delivery.customer.lng;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _MapPreview extends StatefulWidget {
  const _MapPreview({required this.delivery});
  final Delivery delivery;

  @override
  State<_MapPreview> createState() => _MapPreviewState();
}

class _MapPreviewState extends State<_MapPreview> {
  final MapController _mapController = MapController();
  int _lastFittedPointCount = -1;
  bool _mapReady = false;
  bool _requestedPreview = false;

  bool _isValidCoord(LatLng p) {
    return p.latitude >= -90 &&
        p.latitude <= 90 &&
        p.longitude >= -180 &&
        p.longitude <= 180 &&
        (p.latitude != 0 || p.longitude != 0);
  }

  List<LatLng> _collectBoundsPoints(
    LatLng store,
    LatLng customer,
    List<LatLng> routePoints,
  ) {
    final pts = <LatLng>[];
    if (_isValidCoord(store)) pts.add(store);
    if (_isValidCoord(customer)) pts.add(customer);
    for (final p in routePoints) {
      if (_isValidCoord(p)) pts.add(p);
    }
    return pts;
  }

  bool _hasDistinctBounds(List<LatLng> pts) {
    if (pts.length < 2) return false;
    final first = pts.first;
    return pts.any(
      (p) =>
          (p.latitude - first.latitude).abs() > 0.0001 ||
          (p.longitude - first.longitude).abs() > 0.0001,
    );
  }

  void _fitBounds(List<LatLng> pts) {
    if (!_mapReady || !_hasDistinctBounds(pts)) return;
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(pts),
          padding: const EdgeInsets.all(32),
          maxZoom: 16.5,
        ),
      );
    } catch (_) {
      // Ignora si el mapa aún no termina de montar el viewport.
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = widget.delivery;
    final controller = context.watch<DeliveryController>();
    final store = LatLng(delivery.store.lat, delivery.store.lng);
    final customer = LatLng(delivery.customer.lat, delivery.customer.lng);
    final hasRealRoute = controller.activeRoutePoints.length > 2;
    final routePoints = controller.activeRoutePoints.length >= 2
        ? controller.activeRoutePoints
        : [store, customer];

    if (!hasRealRoute && !_requestedPreview) {
      _requestedPreview = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<DeliveryController>().ensureRoutePreview(
            targetDelivery: delivery,
          );
        }
      });
    }

    final allPts = _collectBoundsPoints(store, customer, routePoints);
    final canFit = _hasDistinctBounds(allPts);

    if (_mapReady && routePoints.length != _lastFittedPointCount) {
      _lastFittedPointCount = routePoints.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitBounds(allPts);
      });
    }

    final fallbackCenter = _isValidCoord(store)
        ? store
        : (_isValidCoord(customer) ? customer : const LatLng(10.4701, -64.1682));

    final etaMinutes = controller.activeEtaSeconds != null
        ? (controller.activeEtaSeconds! / 60).ceil().clamp(1, 999)
        : null;
    final distanceKm = controller.activeDistanceMeters != null
        ? controller.activeDistanceMeters! / 1000.0
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: () {
        context.read<DeliveryController>().ensureRoutePreview(
          targetDelivery: delivery,
        );
        context.go('/?tab=1');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 230,
          child: Stack(
            children: [
              AbsorbPointer(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    backgroundColor: kRideryMapBg,
                    initialCenter: fallbackCenter,
                    initialZoom: 13.5,
                    minZoom: 3.0,
                    maxZoom: 19.5,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    initialCameraFit: canFit
                        ? CameraFit.bounds(
                            bounds: LatLngBounds.fromPoints(allPts),
                            padding: const EdgeInsets.all(32),
                            maxZoom: 16.5,
                          )
                        : null,
                    onMapReady: () {
                      _mapReady = true;
                      _lastFittedPointCount = routePoints.length;
                      _fitBounds(allPts);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: kRideryDarkTileUrl,
                      userAgentPackageName: 'com.klk.klk_delivery',
                      minZoom: 3,
                      maxZoom: 19.5,
                      maxNativeZoom: 19,
                      keepBuffer: 4,
                      panBuffer: 2,
                      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                    ),
                    PolylineLayer(polylines: buildRideryPolylines(routePoints)),
                    MarkerLayer(
                      markers: [
                        if (_isValidCoord(store))
                          Marker(
                            point: store,
                            width: 30,
                            height: 30,
                            child: const DestinationPinMarker(
                              color: kRouteElectricBlue,
                            ),
                          ),
                        if (_isValidCoord(customer))
                          Marker(
                            point: customer,
                            width: 30,
                            height: 30,
                            child: const DestinationPinMarker(
                              color: kRideryMintAccent,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (etaMinutes != null)
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: RideryEtaCalloutMarker(
                        etaMinutes: etaMinutes,
                        label: distanceKm != null
                            ? 'Ruta · ${distanceKm.toStringAsFixed(1)} km'
                            : 'Destino',
                        subtitle: delivery.customer.address,
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: kRiderySurfaceDark.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.open_in_full_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Doble toque para ampliar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _StatusTimeline extends StatelessWidget {
  const _StatusTimeline({required this.current});
  final DeliveryStatus current;

  static const flow = [
    DeliveryStatus.asignado,
    DeliveryStatus.aceptado,
    DeliveryStatus.enTienda,
    DeliveryStatus.enCamino,
    DeliveryStatus.entregado,
  ];

  @override
  Widget build(BuildContext context) {
    final currentIndex = flow.indexOf(current);
    return Column(
      children: [
        for (var i = 0; i < flow.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: i <= currentIndex
                          ? AppColors.primary
                          : AppColors.border,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      i <= currentIndex ? Icons.check : Icons.circle,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                  if (i < flow.length - 1)
                    Container(
                      width: 2,
                      height: 28,
                      color: i < currentIndex
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    flow[i].label,
                    style: TextStyle(
                      fontWeight: i == currentIndex
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i <= currentIndex
                          ? AppColors.ink
                          : AppColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ActionBar extends StatefulWidget {
  const _ActionBar({required this.delivery});
  final Delivery delivery;

  @override
  State<_ActionBar> createState() => _ActionBarState();
}

class _ActionBarState extends State<_ActionBar> {
  bool _submitting = false;

  Future<void> _handlePress() async {
    if (_submitting) return;
    final delivery = widget.delivery;
    if (delivery.status == DeliveryStatus.enCamino) {
      context.go('/delivery/${delivery.id}/confirm');
      return;
    }

    setState(() => _submitting = true);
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
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = widget.delivery;
    final nextLabel = delivery.status.nextActionLabel;
    if (nextLabel == null) return const SizedBox.shrink();

    final controllerBusy = context.watch<DeliveryController>().isAdvancing;
    final isBusy = _submitting || controllerBusy;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: ElevatedButton(
          onPressed: isBusy ? null : _handlePress,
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
              : Text(nextLabel),
        ),
      ),
    );
  }
}
