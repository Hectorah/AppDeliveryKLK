import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class KlkDeliveryApp extends StatefulWidget {
  const KlkDeliveryApp({super.key});

  @override
  State<KlkDeliveryApp> createState() => _KlkDeliveryAppState();
}

class _KlkDeliveryAppState extends State<KlkDeliveryApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouter.build(context);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'KLK Delivery',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
    );
  }
}
