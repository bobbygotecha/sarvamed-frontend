import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Where the phone is, as the parts of an address. Null when location is
/// off or the person said no.
class Located {
  const Located(
      {required this.line, required this.area, required this.city, required this.state, required this.pincode, this.lat, this.lng});
  final String line;
  final String area;
  final String city;
  final String state;
  final String pincode;
  final double? lat;
  final double? lng;
}

Future<Located?> locate() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
  final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
  final marks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
  final m = marks.isEmpty ? null : marks.first;
  return Located(
    line: [m?.name, m?.street].whereType<String>().where((e) => e.isNotEmpty).toSet().join(', '),
    area: m?.subLocality ?? '',
    city: m?.locality ?? '',
    state: m?.administrativeArea ?? '',
    pincode: m?.postalCode ?? '',
    lat: pos.latitude,
    lng: pos.longitude,
  );
}

/// True when the person turned location off for the app for good, so the
/// only way back is the Settings app.
Future<bool> locationBlocked() async => await Geolocator.checkPermission() == LocationPermission.deniedForever;

Future<void> openLocationSettings() => Geolocator.openAppSettings();

/// Asks for location while the app is in use. Returns whether it is allowed.
Future<bool> requestLocation() async {
  try {
    final p = await Geolocator.requestPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  } catch (_) {
    return false;
  }
}
