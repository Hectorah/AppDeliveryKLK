import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import '../../tracking/data/location_service.dart';
import '../../tracking/data/push_service.dart';
import '../../tracking/data/tracking_socket_service.dart';
import '../data/tenant_discovery_service.dart';
import '../domain/auth_repository.dart';

class SessionController extends ChangeNotifier {
  SessionController(
    this._authRepository, {
    required TokenStorage tokenStorage,
    required ApiClient apiClient,
    required TenantDiscoveryService tenantDiscovery,
    required TrackingSocketService trackingSocket,
    required LocationService locationService,
    required PushService pushService,
  })  : _tokenStorage = tokenStorage,
        _apiClient = apiClient,
        _tenantDiscovery = tenantDiscovery,
        _trackingSocket = trackingSocket,
        _locationService = locationService,
        _pushService = pushService {
    _apiClient.setSessionRevokedHandler(_handleForcedLogout);
    _revokedSub = _trackingSocket.revokedEvents.listen(_handleForcedLogout);
  }

  final AuthRepository _authRepository;
  final TokenStorage _tokenStorage;
  final ApiClient _apiClient;
  final TenantDiscoveryService _tenantDiscovery;
  final TrackingSocketService _trackingSocket;
  final LocationService _locationService;
  final PushService _pushService;
  StreamSubscription<String>? _revokedSub;

  bool isLoggedIn = false;
  bool isLoading = false;
  bool requiresPasswordChange = false;
  bool showDriverAmount = false;
  int gpsIntervalSeconds = 4;
  String? error;
  String? forcedLogoutMessage;

  TenantConfig? linkedTenant;
  String? suggestedUserFromQr;

  String driverName = 'Repartidor KLK';
  String storeName = 'Sin tienda vinculada';
  String phone = '';
  String vehicle = '';
  String tiendaId = '';
  String codigoTienda = '';
  String? token;
  String _lastLoginPassword = '';

  String get lastLoginPassword => _lastLoginPassword;

  Future<void> init() async {
    linkedTenant = await _tokenStorage.readTenant();
    if (linkedTenant != null && linkedTenant!.apiBaseUrl.isNotEmpty) {
      _apiClient.updateBaseUrl(linkedTenant!.apiBaseUrl);
      storeName = linkedTenant!.nombreComercial;
      codigoTienda = linkedTenant!.codigoTienda;
    }
    await restore();
    notifyListeners();
  }

  /// Vincula la App Delivery Universal a un cliente KLK mediante código corto o QR del Panel Admin.
  Future<TenantConfig> linkTenant(String rawCodeOrQr) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final parsed = _tenantDiscovery.parseInput(rawCodeOrQr);
      final config = await _tenantDiscovery.resolveTenant(parsed.codigoTienda);
      await _tokenStorage.saveTenant(config);
      _apiClient.updateBaseUrl(config.apiBaseUrl);
      linkedTenant = config;
      suggestedUserFromQr = parsed.suggestedUser;
      storeName = config.nombreComercial;
      codigoTienda = config.codigoTienda;
      return config;
    } catch (e) {
      error = e.toString().replaceFirst('StateError: ', '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> unlinkTenant() async {
    await _tokenStorage.clearTenant();
    linkedTenant = null;
    suggestedUserFromQr = null;
    storeName = 'Sin tienda vinculada';
    notifyListeners();
  }

  Future<void> login({required String user, required String password}) async {
    isLoading = true;
    error = null;
    forcedLogoutMessage = null;
    notifyListeners();
    try {
      if (linkedTenant != null) {
        // Refresco silencioso del endpoint por si el cliente cambió de servidor
        try {
          final fresh = await _tenantDiscovery.resolveTenant(linkedTenant!.codigoTienda);
          await _tokenStorage.saveTenant(fresh);
          linkedTenant = fresh;
          _apiClient.updateBaseUrl(fresh.apiBaseUrl);
        } catch (_) {}
      }

      final session = await _authRepository.login(user: user, password: password);
      _lastLoginPassword = password;
      _applySession(session);
      await _postLoginConnect(session);
    } catch (e) {
      error = e.toString().replaceFirst('StateError: ', '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await _authRepository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _lastLoginPassword = newPassword;
      requiresPasswordChange = false;
    } catch (e) {
      error = e.toString().replaceFirst('StateError: ', '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> restore() async {
    final session = await _authRepository.restoreSession();
    if (session != null) {
      _applySession(session);
      await _postLoginConnect(session);
      notifyListeners();
    }
  }

  Future<void> _postLoginConnect(AuthSession session) async {
    final socketUrl = session.socketUrl.isNotEmpty
        ? session.socketUrl
        : (linkedTenant?.socketUrl ?? '');
    await _trackingSocket.connect(overrideSocketUrl: socketUrl);
    await _pushService.init();
    final fcm = await _pushService.getToken();
    if (fcm != null && fcm.isNotEmpty) {
      try {
        await _authRepository.registerFcmToken(fcm);
      } catch (_) {}
    }
  }

  /// Corte en vivo: detiene GPS, desconecta socket, limpia tokens y expulsa a Login.
  Future<void> _handleForcedLogout(String reason) async {
    if (!isLoggedIn) return;
    forcedLogoutMessage = reason;
    await _locationService.stopTracking();
    await _trackingSocket.disconnect();
    await _tokenStorage.clear();
    isLoggedIn = false;
    requiresPasswordChange = false;
    token = null;
    _lastLoginPassword = '';
    notifyListeners();
  }

  Future<void> logout() async {
    await _locationService.stopTracking();
    await _trackingSocket.disconnect();
    await _authRepository.logout();
    isLoggedIn = false;
    requiresPasswordChange = false;
    token = null;
    _lastLoginPassword = '';
    notifyListeners();
  }

  void _applySession(AuthSession session) {
    token = session.token;
    driverName = session.driverName;
    storeName = session.storeName;
    phone = session.phone;
    vehicle = session.vehicle;
    tiendaId = session.tiendaId;
    codigoTienda = session.codigoTienda;
    requiresPasswordChange = session.requiresPasswordChange;
    showDriverAmount = session.showDriverAmount;
    gpsIntervalSeconds = session.gpsIntervalSeconds;
    isLoggedIn = true;
  }

  @override
  void dispose() {
    _revokedSub?.cancel();
    super.dispose();
  }
}
