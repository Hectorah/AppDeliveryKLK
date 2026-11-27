import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/session_controller.dart';
import '../../delivery/presentation/active_map_screen.dart';
import '../../delivery/presentation/deliveries_screen.dart';
import '../../delivery/presentation/delivery_controller.dart';
import '../../delivery/presentation/rides_history_screen.dart';
import '../../profile/presentation/profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DeliveryController>().refresh();
    });
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _index = widget.initialTab.clamp(0, 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final delivery = context.watch<DeliveryController>();
    final pages = const [
      DeliveriesScreen(),
      ActiveMapScreen(),
      RidesHistoryScreen(),
      ProfileScreen(),
    ];

    const titles = ['Entregas', 'Ruta activa', 'Carreras', 'Perfil'];

    return Scaffold(
      appBar: _index == 1
          ? null
          : AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_index == 0) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/logo/delivery.png',
                            width: 28,
                            height: 28,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(titles[_index]),
                    ],
                  ),
                  Text(
                    session.storeName,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      Text(
                        delivery.isOnline ? 'En línea' : 'Offline',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: delivery.isOnline
                                  ? AppColors.success
                                  : AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      Switch.adaptive(
                        value: delivery.isOnline,
                        activeThumbColor: AppColors.success,
                        onChanged: delivery.setOnline,
                      ),
                    ],
                  ),
                ),
              ],
            ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2_rounded),
            label: 'Entregas',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Mapa',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Carreras',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
