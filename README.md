# KLK Delivery (MVP visual + capa de integración)

App Flutter aislada para repartidores (Android/iOS). No depende de `ecommerce_emporium` ni `APIEcommerceAB` para ejecutarse en modo mock.

## Ejecutar

```powershell
flutter pub get
flutter run -d android
```

## Modo mock / integración real

Por defecto usa mocks (`USE_MOCKS=true`).

```powershell
flutter run \
  --dart-define=USE_MOCKS=false \
  --dart-define=APP_ENV=dev \
  --dart-define=API_BASE_URL=https://api.tu-dominio.com \
  --dart-define=SOCKET_BASE_URL=https://tracking.tu-dominio.com
```

## Arquitectura preparada

- **Config**: `lib/core/config/app_env.dart`
- **Red**: `lib/core/network/api_client.dart` (Dio + token), `token_storage.dart`
- **Contratos dominio**: `delivery_repository.dart`, `auth_repository.dart`
- **Implementaciones**: mock + API (`Mock*Repository`, `Api*Repository`)
- **DTOs**: `features/delivery/data/dto/delivery_dto.dart`
- **Tracking**: interfaces/impl para socket (`TrackingSocketService`), ubicación (`LocationService`), push (`PushService`)
- **Estado UI**: `SessionController`, `DeliveryController` (Provider)

## Estado actual

- UI navegable con datos mock.
- Integración real preparada a nivel de interfaces/DTO/config.
- FCM/GPS background real requieren configuración de plataforma/Firebase al conectar backend.