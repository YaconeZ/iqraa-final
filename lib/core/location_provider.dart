import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'settings_provider.dart';

class GeoPoint {
  final double lat, lng;
  final String? name;
  const GeoPoint(this.lat, this.lng, [this.name]);

  @override
  bool operator ==(Object o) => o is GeoPoint && o.lat == lat && o.lng == lng && o.name == name;
  @override
  int get hashCode => Object.hash(lat, lng, name);
}

/// Ubicación manual si está elegida; si no, GPS (el permiso se pide solo aquí).
final geoProvider = FutureProvider<GeoPoint>((ref) async {
  final useManual = ref.watch(settingsProvider.select((s) => s.useManual));
  final lat = ref.watch(settingsProvider.select((s) => s.manualLat));
  final lng = ref.watch(settingsProvider.select((s) => s.manualLng));
  final name = ref.watch(settingsProvider.select((s) => s.manualName));

  if (useManual) {
    if (lat == null || lng == null) throw Exception('manual_missing');
    return GeoPoint(lat, lng, name.isEmpty ? null : name);
  }
  if (!await Geolocator.isLocationServiceEnabled()) throw Exception('location_service_disabled');
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
    throw Exception('location_denied');
  }
  // La última posición acelera la entrada, pero no debe quedar congelada durante
  // días: se usa solo como respaldo mientras se solicita una lectura actual.
  final cached = await Geolocator.getLastKnownPosition();
  if (cached != null &&
      DateTime.now().difference(cached.timestamp).abs() < const Duration(minutes: 20)) {
    return GeoPoint(cached.latitude, cached.longitude);
  }
  final p = await Geolocator.getCurrentPosition(
    desiredAccuracy: LocationAccuracy.medium,
    timeLimit: const Duration(seconds: 12),
  );
  return GeoPoint(p.latitude, p.longitude);
});
