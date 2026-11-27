import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/config/app_env.dart';

class LocationPoint {
  final double lat;
  final double lng;
  final double? heading;
  final double? speed;
  final double? accuracy;
  final DateTime timestamp;
  const LocationPoint({
    required this.lat,
    required this.lng,
    this.heading,
    this.speed,
    this.accuracy,
    required this.timestamp,
  });
}

abstract class LocationService {
  Stream<LocationPoint> get stream;
  Future<bool> ensurePermissions();
  Future<LocationPoint?> getCurrentLocation();
  Future<void> startTracking({int? intervalSeconds});
  Future<void> stopTracking();
}

class MockLocationService implements LocationService {
  final _ctrl = StreamController<LocationPoint>.broadcast();
  Timer? _timer;

  @override
  Stream<LocationPoint> get stream => _ctrl.stream;

  @override
  Future<bool> ensurePermissions() async => true;

  @override
  Future<LocationPoint?> getCurrentLocation() async => LocationPoint(
        lat: 10.4822102,
        lng: -66.8624729,
        heading: 90,
        speed: 25.0,
        accuracy: 6.0,
        timestamp: DateTime.now(),
      );

  @override
  Future<void> startTracking({int? intervalSeconds}) async {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: intervalSeconds ?? 4), (_) {
      _ctrl.add(LocationPoint(
        lat: 10.471781,
        lng: -66.607072,
        heading: 90,
        speed: 25.0,
        accuracy: 6.0,
        timestamp: DateTime.now(),
      ));
    });
  }

  @override
  Future<void> stopTracking() async {
    _timer?.cancel();
    _timer = null;
  }
}

class GeolocatorLocationService implements LocationService {
  final _ctrl = StreamController<LocationPoint>.broadcast();
  StreamSubscription<Position>? _sub;

  @override
  Stream<LocationPoint> get stream => _ctrl.stream;

  @override
  Future<bool> ensurePermissions() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  @override
  Future<LocationPoint?> getCurrentLocation() async {
    try {
      final ok = await ensurePermissions();
      if (!ok) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return LocationPoint(
        lat: pos.latitude,
        lng: pos.longitude,
        heading: pos.heading,
        speed: pos.speed >= 0 ? pos.speed * 3.6 : null,
        accuracy: pos.accuracy,
        timestamp: pos.timestamp,
      );
    } catch (_) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last == null) return null;
        return LocationPoint(
          lat: last.latitude,
          lng: last.longitude,
          heading: last.heading,
          speed: last.speed >= 0 ? last.speed * 3.6 : null,
          accuracy: last.accuracy,
          timestamp: last.timestamp,
        );
      } catch (_) {
        return null;
      }
    }
  }

  LocationSettings _buildSettings(int intervalSec) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: AppEnv.gpsDistanceFilterMeters,
        intervalDuration: Duration(seconds: intervalSec),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'KLK Delivery — Entrega en curso',
          notificationText: 'Compartiendo ubicación en tiempo real con tu entrega activa.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: AppEnv.gpsDistanceFilterMeters,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: AppEnv.gpsDistanceFilterMeters,
    );
  }

  @override
  Future<void> startTracking({int? intervalSeconds}) async {
    final ok = await ensurePermissions();
    if (!ok) throw StateError('Permisos de ubicación no concedidos');
    await _sub?.cancel();

    final interval = intervalSeconds ?? AppEnv.gpsIntervalSeconds;
    _sub = Geolocator.getPositionStream(
      locationSettings: _buildSettings(interval),
    ).listen((pos) {
      _ctrl.add(LocationPoint(
        lat: pos.latitude,
        lng: pos.longitude,
        heading: pos.heading,
        speed: pos.speed >= 0 ? pos.speed * 3.6 : null,
        accuracy: pos.accuracy,
        timestamp: pos.timestamp,
      ));
    });
  }

  @override
  Future<void> stopTracking() async {
    await _sub?.cancel();
    _sub = null;
  }
}
