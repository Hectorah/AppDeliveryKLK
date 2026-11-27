import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/delivery/presentation/confirm_delivery_screen.dart';
import '../../features/delivery/presentation/delivery_detail_screen.dart';
import '../../features/home/presentation/home_shell.dart';

class AppRouter {
  static GoRouter build(BuildContext context) {
    final session = context.read<SessionController>();
    return GoRouter(
      initialLocation: '/login',
      refreshListenable: session,
      redirect: (context, state) {
        final loggedIn = session.isLoggedIn;
        final needsPwd = session.requiresPasswordChange;
        final loc = state.matchedLocation;

        if (!loggedIn) {
          return loc == '/login' ? null : '/login';
        }
        if (needsPwd) {
          return loc == '/change-password' ? null : '/change-password';
        }
        if (loc == '/login' || loc == '/change-password') {
          return '/';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/change-password',
          builder: (context, state) => const ChangePasswordScreen(),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) {
            final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0;
            return HomeShell(initialTab: tab.clamp(0, 3));
          },
          routes: [
            GoRoute(
              path: 'delivery/:id',
              builder: (context, state) => DeliveryDetailScreen(
                deliveryId: state.pathParameters['id']!,
              ),
              routes: [
                GoRoute(
                  path: 'confirm',
                  builder: (context, state) => ConfirmDeliveryScreen(
                    deliveryId: state.pathParameters['id']!,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
