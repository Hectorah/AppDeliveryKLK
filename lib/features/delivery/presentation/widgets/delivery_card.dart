import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/delivery.dart';
import 'status_chip.dart';

class DeliveryCard extends StatelessWidget {
  const DeliveryCard({super.key, required this.delivery});

  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => context.go('/delivery/${delivery.id}'),
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        delivery.orderCode,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        delivery.store.name,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusChip(status: delivery.status),
              ],
            ),
            const SizedBox(height: 14),
            _InfoRow(
              icon: Icons.place_outlined,
              text: delivery.customer.address,
            ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.person_outline_rounded,
              text: delivery.customer.name,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Meta(
                  icon: Icons.route_rounded,
                  label: delivery.distanceKm != null
                      ? '${delivery.distanceKm!.toStringAsFixed(1)} km'
                      : '--',
                ),
                const SizedBox(width: 12),
                _Meta(
                  icon: Icons.schedule_rounded,
                  label: delivery.etaMinutes != null && delivery.etaMinutes! > 0
                      ? '${delivery.etaMinutes} min'
                      : Formatters.time.format(delivery.createdAt),
                ),
                const Spacer(),
                Text(
                  Formatters.currency.format(delivery.total),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.primary,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
