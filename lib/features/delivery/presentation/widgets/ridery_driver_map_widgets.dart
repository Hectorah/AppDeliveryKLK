import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

/// Tiles MapTiler Dark Mode (256px @2x retina) — estética oscura azul-noche estilo Ridery.
const String kRideryDarkTileUrl =
    'https://api.maptiler.com/maps/streets-v2-dark/256/{z}/{x}/{y}@2x.png?key=UnQdFkUvigazJNI9rvYY';

const Color kRideryMapBg = Color(0xFF0E1324);
const Color kRiderySurfaceDark = Color(0xFF1C2237);
const Color kRouteElectricBlue = Color(0xFF2962FF);
const Color kRouteCoreGlow = Color(0xFF60A5FA);
const Color kRideryMintAccent = Color(0xFF2DD4BF);

List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  while (index < encoded.length) {
    var shift = 0;
    var result = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    final dLat = (result & 1) != 0 ? -((result >> 1) + 1) : (result >> 1);
    lat += dLat;

    shift = 0;
    result = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    final dLng = (result & 1) != 0 ? -((result >> 1) + 1) : (result >> 1);
    lng += dLng;

    final latVal = lat / 1e5;
    final lngVal = lng / 1e5;
    if (latVal >= -90 && latVal <= 90 && lngVal >= -180 && lngVal <= 180) {
      points.add(LatLng(latVal, lngVal));
    }
  }
  return points;
}

double haversineMeters(LatLng a, LatLng b) {
  const r = 6371000.0;
  final dLat = (b.latitude - a.latitude) * math.pi / 180;
  final dLng = (b.longitude - a.longitude) * math.pi / 180;
  final x =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(a.latitude * math.pi / 180) *
          math.cos(b.latitude * math.pi / 180) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return r * 2 * math.atan2(math.sqrt(x), math.sqrt(1 - x));
}

double calculateBearing(LatLng from, LatLng to) {
  final lat1 = from.latitude * math.pi / 180;
  final lat2 = to.latitude * math.pi / 180;
  final dLng = (to.longitude - from.longitude) * math.pi / 180;
  final y = math.sin(dLng) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
  final deg = math.atan2(y, x) * 180 / math.pi;
  return (deg + 360) % 360;
}

double interpolateShortestAngle(double fromDeg, double toDeg, double t) {
  var diff = ((toDeg - fromDeg + 540) % 360) - 180;
  if (diff < -180) diff += 360;
  return (fromDeg + diff * t + 360) % 360;
}

LatLng offsetPointAhead(LatLng origin, double headingDegrees, double meters) {
  const earthRadiusM = 6371000.0;
  final rad = headingDegrees * math.pi / 180;
  final dLat = (meters * math.cos(rad)) / earthRadiusM * (180 / math.pi);
  final cosLat = math
      .cos(origin.latitude * math.pi / 180)
      .abs()
      .clamp(0.1, 1.0);
  final dLng =
      (meters * math.sin(rad)) / (earthRadiusM * cosLat) * (180 / math.pi);
  return LatLng(origin.latitude + dLat, origin.longitude + dLng);
}

List<LatLng> trimRemainingPolyline(LatLng driverPos, List<LatLng> fullRoute) {
  if (fullRoute.length < 2) return fullRoute;
  final cosLat = math.cos(driverPos.latitude * math.pi / 180);
  double toX(LatLng p) => p.longitude * 111320 * cosLat;
  double toY(LatLng p) => p.latitude * 110540;

  final px = toX(driverPos);
  final py = toY(driverPos);
  var minDist = double.infinity;
  var bestIdx = 0;
  var bestT = 0.0;

  for (var i = 0; i < fullRoute.length - 1; i++) {
    final ax = toX(fullRoute[i]);
    final ay = toY(fullRoute[i]);
    final bx = toX(fullRoute[i + 1]);
    final by = toY(fullRoute[i + 1]);
    final dx = bx - ax;
    final dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    var t = 0.0;
    if (lenSq > 0) {
      t = (((px - ax) * dx + (py - ay) * dy) / lenSq).clamp(0.0, 1.0);
    }
    final dist = math.sqrt(
      (px - (ax + t * dx)) * (px - (ax + t * dx)) +
          (py - (ay + t * dy)) * (py - (ay + t * dy)),
    );
    if (dist < minDist) {
      minDist = dist;
      bestIdx = i;
      bestT = t;
    }
  }

  final a = fullRoute[bestIdx];
  final b = fullRoute[bestIdx + 1];
  final snapped = LatLng(
    a.latitude + (b.latitude - a.latitude) * bestT,
    a.longitude + (b.longitude - a.longitude) * bestT,
  );
  final tail = fullRoute.sublist(bestIdx + 1);
  // Mantiene la polilínea pegada a la calle real sin dibujar rectas diagonales sobre cuadras
  return [snapped, ...tail];
}

String normalizePhoneForWhatsapp(String rawPhone) {
  var digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0') && digits.length == 11) {
    digits = '58${digits.substring(1)}';
  } else if (digits.length == 10 && digits.startsWith('4')) {
    digits = '58$digits';
  }
  return digits;
}

Uri buildWhatsappUri(String rawPhone, String message) {
  final phone = normalizePhoneForWhatsapp(rawPhone);
  return Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
}

Uri buildTelUri(String rawPhone) {
  final cleaned = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
  return Uri(scheme: 'tel', path: cleaned);
}

/// Polilínea luminosa (glow azul eléctrico sobre fondo oscuro Ridery).
List<Polyline> buildRideryPolylines(List<LatLng> points) {
  if (points.length < 2) return const [];
  return [
    Polyline(
      points: points,
      color: kRouteElectricBlue.withValues(alpha: 0.28),
      strokeWidth: 13.0,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    Polyline(
      points: points,
      color: kRouteElectricBlue,
      strokeWidth: 6.0,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
    Polyline(
      points: points,
      color: kRouteCoreGlow.withValues(alpha: 0.75),
      strokeWidth: 2.0,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    ),
  ];
}

class RideryEtaCalloutMarker extends StatelessWidget {
  const RideryEtaCalloutMarker({
    super.key,
    required this.etaMinutes,
    required this.label,
    required this.subtitle,
  });

  final int etaMinutes;
  final String label;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 260),
      decoration: BoxDecoration(
        color: kRiderySurfaceDark,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            color: kRouteElectricBlue,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$etaMinutes',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    height: 1.0,
                  ),
                ),
                const Text(
                  'min',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Marcador top-down 2D/3D de la moto visto desde arriba, con halo luminoso en modo oscuro.
class TopDownMotoMarker extends StatelessWidget {
  const TopDownMotoMarker({super.key, required this.headingDegrees});
  final double headingDegrees;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: (headingDegrees * math.pi) / 180,
      child: CustomPaint(
        size: const Size(54, 54),
        painter: _TopDownMotoPainter(),
      ),
    );
  }
}

class _TopDownMotoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawCircle(
      Offset(cx, cy),
      23,
      Paint()..color = kRouteElectricBlue.withValues(alpha: 0.26),
    );
    canvas.drawCircle(
      Offset(cx, cy),
      18,
      Paint()
        ..color = kRouteCoreGlow.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - 13), width: 5, height: 10),
        const Radius.circular(2.5),
      ),
      Paint()..color = const Color(0xFF94A3B8),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy + 13), width: 6, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF94A3B8),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - 8), width: 19, height: 3.5),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - 1), width: 11, height: 22),
        const Radius.circular(5.5),
      ),
      Paint()..color = kRouteElectricBlue,
    );
    canvas.drawCircle(
      Offset(cx, cy - 12),
      2.6,
      Paint()..color = const Color(0xFFFEF08A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy + 8), width: 13, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = kRideryMintAccent,
    );
    canvas.drawCircle(Offset(cx, cy - 2), 5.6, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(cx, cy - 3), 3.6, Paint()..color = kRideryMapBg);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Marcador de anillo luminoso estilo Ridery.
class DestinationPinMarker extends StatelessWidget {
  const DestinationPinMarker({super.key, this.color = kRideryMintAccent});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.24),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: kRideryMapBg,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 3.5),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8),
          ],
        ),
      ),
    );
  }
}
