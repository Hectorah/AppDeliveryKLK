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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    delivery.zone,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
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
                  _line(Icons.info_outline_rounded, delivery.customer.reference),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Tienda / retiro',
            child: _line(Icons.storefront_outlined, '${delivery.store.name}\n${delivery.store.address}'),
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
                          Text('x${i.qty}', style: const TextStyle(fontWeight: FontWeight.w600)),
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
              icon: const Icon(Icons.report_problem_outlined, color: AppColors.danger),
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

  static Future<void> _reportIncident(BuildContext context, Delivery delivery) async {
    final motivoCtrl = TextEditingController();
    final estado = delivery.status == DeliveryStatus.enCamino ? 'fallido' : 'cancelado';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(estado == 'fallido' ? 'Reportar entrega fallida' : 'Cancelar asignación'),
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
      await context.read<DeliveryController>().reportException(delivery.id, estado, motivo);
      if (context.mounted) context.go('/');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.delivery});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final store = LatLng(delivery.store.lat, delivery.store.lng);
    final customer = LatLng(delivery.customer.lat, delivery.customer.lng);
    final center = LatLng(
      (store.latitude + customer.latitude) / 2,
      (store.longitude + customer.longitude) / 2,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(initialCenter: center, initialZoom: 13),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.klk.klk_delivery',
            ),
            PolylineLayer(
              polylines: [Polyline(points: [store, customer], strokeWidth: 4, color: AppColors.primary)],
            ),
            MarkerLayer(
              markers: [
                Marker(point: store, width: 40, height: 40, child: const _Pin(icon: Icons.storefront_rounded, color: AppColors.warning)),
                Marker(point: customer, width: 40, height: 40, child: const _Pin(icon: Icons.location_pin, color: AppColors.danger)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.color});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8)],
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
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
                      color: i <= currentIndex ? AppColors.primary : AppColors.border,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(i <= currentIndex ? Icons.check : Icons.circle, size: 12, color: Colors.white),
                  ),
                  if (i < flow.length - 1)
                    Container(width: 2, height: 28, color: i < currentIndex ? AppColors.primary : AppColors.border),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    flow[i].label,
                    style: TextStyle(
                      fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w500,
                      color: i <= currentIndex ? AppColors.ink : AppColors.muted,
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

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.delivery});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final nextLabel = delivery.status.nextActionLabel;
    if (nextLabel == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: ElevatedButton(
          onPressed: () async {
            if (delivery.status == DeliveryStatus.enCamino) {
              context.go('/delivery/${delivery.id}/confirm');
              return;
            }
            await context.read<DeliveryController>().advance(delivery.id);
          },
          child: Text(nextLabel),
        ),
      ),
    );
  }
}
