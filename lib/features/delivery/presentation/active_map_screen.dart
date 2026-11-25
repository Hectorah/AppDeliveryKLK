import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/delivery.dart';
import 'delivery_controller.dart';
import 'widgets/status_chip.dart';

class ActiveMapScreen extends StatelessWidget {
  const ActiveMapScreen({super.key});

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
              Text('No hay ruta activa', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Cuando aceptes una entrega, verás aquí la ruta y el seguimiento en vivo.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    final store = LatLng(delivery.store.lat, delivery.store.lng);
    final customer = LatLng(delivery.customer.lat, delivery.customer.lng);
    final driver = LatLng(
      (delivery.store.lat + delivery.customer.lat) / 2,
      (delivery.store.lng + delivery.customer.lng) / 2,
    );

    return Column(
      children: [
        Expanded(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: driver,
              initialZoom: 13.4,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.klk.klk_delivery',
              ),
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [store, driver, customer],
                    strokeWidth: 4,
                    color: AppColors.primary,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  _marker(store, Icons.storefront_rounded, AppColors.warning),
                  _marker(driver, Icons.delivery_dining_rounded, AppColors.primary),
                  _marker(customer, Icons.location_pin, AppColors.danger),
                ],
              ),
            ],
          ),
        ),
        _BottomCard(delivery: delivery),
      ],
    );
  }

  Marker _marker(LatLng point, IconData icon, Color color) {
    return Marker(
      point: point,
      width: 44,
      height: 44,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10),
          ],
        ),
        child: Icon(icon, color: color),
      ),
    );
  }
}

class _BottomCard extends StatelessWidget {
  const _BottomCard({required this.delivery});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(delivery.orderCode, style: Theme.of(context).textTheme.titleLarge),
                ),
                StatusChip(status: delivery.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(delivery.customer.address, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.go('/delivery/${delivery.id}'),
                child: const Text('Ver detalle de entrega'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
