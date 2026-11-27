import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../auth/presentation/session_controller.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final themeCtrl = context.watch<ThemeController>();
    final isDark = themeCtrl.isDarkEffective(context);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.navy, AppColors.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                child: const Icon(Icons.person, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.driverName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    Text(
                      session.storeName,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Card(
          child: Column(
            children: [
              _Tile(icon: Icons.phone_outlined, label: 'Teléfono', value: session.phone),
              const Divider(),
              _Tile(icon: Icons.two_wheeler_rounded, label: 'Vehículo', value: session.vehicle),
              const Divider(),
              _Tile(icon: Icons.storefront_outlined, label: 'Tienda', value: session.storeName),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Apariencia',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.brightness_auto_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: const Text('Usar tema del teléfono'),
                subtitle: Text(
                  'Se ajusta automático a modo claro u oscuro',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: themeCtrl.followSystem,
                onChanged: (v) => themeCtrl.setFollowSystem(
                  v,
                  platformBrightness: platformBrightness,
                ),
              ),
              const Divider(),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: const Text('Modo oscuro'),
                subtitle: Text(
                  themeCtrl.followSystem
                      ? (isDark ? 'Activo según el teléfono' : 'Claro según el teléfono')
                      : (isDark ? 'Modo oscuro activado' : 'Modo claro activado'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: isDark,
                onChanged: themeCtrl.toggleDarkMode,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () async {
            final sessionCtrl = context.read<SessionController>();
            final shouldLogout = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Cerrar sesión'),
                content: const Text('¿Seguro que deseas cerrar sesión?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                    child: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            );
            if (shouldLogout == true) {
              await sessionCtrl.logout();
            }
          },
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Cerrar sesión'),
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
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
      child: child,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              Text(value, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}
