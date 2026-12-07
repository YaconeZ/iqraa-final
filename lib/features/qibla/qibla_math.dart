import 'dart:math' as math;

const kaabaLat = 21.422487;
const kaabaLng = 39.826206;

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// Rumbo inicial (0-360°, desde el norte verdadero) hacia la Kaaba.
double qiblaBearing(double lat, double lng) {
  final dLng = _rad(kaabaLng - lng);
  final y = math.sin(dLng) * math.cos(_rad(kaabaLat));
  final x = math.cos(_rad(lat)) * math.sin(_rad(kaabaLat)) -
      math.sin(_rad(lat)) * math.cos(_rad(kaabaLat)) * math.cos(dLng);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Distancia gran círculo en km (haversine).
double distanceToKaabaKm(double lat, double lng) {
  const r = 6371.0;
  final dLat = _rad(kaabaLat - lat);
  final dLng = _rad(kaabaLng - lng);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(lat)) * math.cos(_rad(kaabaLat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}
