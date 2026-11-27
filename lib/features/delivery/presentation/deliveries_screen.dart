import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import 'delivery_controller.dart';
import 'widgets/delivery_card.dart';

class DeliveriesScreen extends StatelessWidget {
  const DeliveriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DeliveryController>();
    final active = controller.activeDeliveries;
    final history = controller.historyDeliveries;

    return RefreshIndicator(
      onRefresh: () async => controller.refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SummaryRow(
            active: active.length,
            done: history.length,
          ),
          const SizedBox(height: 20),
          Text('Entregas activas', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          if (active.isEmpty)
            _EmptyCard(
              icon: Icons.inbox_outlined,
              title: 'Sin entregas activas',
              subtitle: 'Cuando te asignen un pedido, aparecerá aquí.',
            )
          else
            ...active.map((d) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DeliveryCard(delivery: d),
                )),
          const SizedBox(height: 12),
          Text('Historial reciente', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          if (history.isEmpty)
            _EmptyCard(
              icon: Icons.history_rounded,
              title: 'Aún no hay historial',
              subtitle: 'Tus entregas completadas se mostrarán aquí.',
            )
          else
            ...history.map((d) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DeliveryCard(delivery: d),
                )),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.active, required this.done});
  final int active;
  final int done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _SummaryCard(label: 'Activas', value: '$active', color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: _SummaryCard(label: 'Completadas', value: '$done', color: AppColors.success)),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.muted, size: 34),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
