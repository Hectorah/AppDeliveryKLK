import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/config/app_env.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/data/api_auth_repository.dart';
import 'features/auth/data/mock_auth_repository.dart';
import 'features/auth/data/tenant_discovery_service.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/auth/presentation/session_controller.dart';
import 'features/delivery/data/api_delivery_repository.dart';
import 'features/delivery/data/delivery_mock_repository.dart';
import 'features/delivery/domain/delivery_repository.dart';
import 'features/delivery/presentation/delivery_controller.dart';
import 'features/tracking/data/location_service.dart';
import 'features/tracking/data/push_service.dart';
import 'features/tracking/data/tracking_socket_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');

  const tokenStorage = TokenStorage();
  final themeController = ThemeController(tokenStorage);
  await themeController.init();
  final apiClient = ApiClient(tokenStorage: tokenStorage);
  final tenantDiscovery = TenantDiscoveryService();

  final AuthRepository authRepository = AppEnv.useMocks
      ? MockAuthRepository()
      : ApiAuthRepository(apiClient, tokenStorage);

  final DeliveryRepository deliveryRepository = AppEnv.useMocks
      ? DeliveryMockRepository()
      : ApiDeliveryRepository(apiClient);

  final trackingSocket = AppEnv.useMocks
      ? NoopTrackingSocketService()
      : SocketIoTrackingService(tokenStorage: tokenStorage);
  final locationService = AppEnv.useMocks
      ? MockLocationService()
      : GeolocatorLocationService();
  final pushService = NoopPushService();

  final sessionController = SessionController(
    authRepository,
    tokenStorage: tokenStorage,
    apiClient: apiClient,
    tenantDiscovery: tenantDiscovery,
    trackingSocket: trackingSocket,
    locationService: locationService,
    pushService: pushService,
  );
  await sessionController.init();

  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStorage>.value(value: tokenStorage),
        Provider<ApiClient>.value(value: apiClient),
        Provider<TenantDiscoveryService>.value(value: tenantDiscovery),
        Provider<AuthRepository>.value(value: authRepository),
        Provider<DeliveryRepository>.value(value: deliveryRepository),
        Provider<TrackingSocketService>.value(value: trackingSocket),
        Provider<LocationService>.value(value: locationService),
        Provider<PushService>.value(value: pushService),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider<SessionController>.value(value: sessionController),
        ChangeNotifierProvider(
          create: (_) => DeliveryController(
            deliveryRepository,
            tokenStorage: tokenStorage,
            locationService: locationService,
            trackingSocket: trackingSocket,
          ),
        ),
      ],
      child: const KlkDeliveryApp(),
    ),
  );
}
