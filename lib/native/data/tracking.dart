import 'dart:math' as math;

/// Where the rider is, from `GET /orders/{publicId}/tracking`.
///
/// The server has sent this in two shapes: the contract's
/// `{status, partner, location: {lat, lng, updatedAt}, destination, etaMinutes}`
/// and the older `{status, partner: {name, mobile, lat, lng, updatedAt}, etaMinutes}`.
/// Both are read; anything missing just leaves that part out.
class RiderFix {
  const RiderFix({
    required this.status,
    this.name = '',
    this.mobile = '',
    this.lat,
    this.lng,
    this.updatedAt,
    this.destLat,
    this.destLng,
    this.etaMinutes,
    this.distanceKm,
  });

  final String status;
  final String name;
  final String mobile;
  final double? lat;
  final double? lng;
  final DateTime? updatedAt;
  final double? destLat;
  final double? destLng;
  final int? etaMinutes;
  final double? distanceKm;

  bool get hasLocation => lat != null && lng != null;

  /// How far the rider is from the delivery address: the server's figure, or
  /// a straight line when both points are known.
  double? get kmAway {
    if (distanceKm != null) return distanceKm;
    if (!hasLocation || destLat == null || destLng == null) return null;
    return haversineKm(lat!, lng!, destLat!, destLng!);
  }

  /// A Google Maps link to the rider's spot (opens the Maps app if installed).
  String? get mapsUrl => hasLocation ? 'https://www.google.com/maps/search/?api=1&query=$lat,$lng' : null;

  /// [destination] is the order's delivery address, used when the tracking
  /// reply has none.
  factory RiderFix.fromJson(Map<String, dynamic> j, {Map<String, dynamic>? destination}) {
    Map<String, dynamic> map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
    double? dbl(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
    final p = map(j['partner']);
    final loc = map(j['location']).isNotEmpty ? map(j['location']) : (map(p['location']).isNotEmpty ? map(p['location']) : p);
    final dest = map(j['destination']).isNotEmpty ? map(j['destination']) : (destination ?? const {});
    final at = loc['updatedAt'] ?? p['updatedAt'] ?? j['updatedAt'];
    final eta = j['etaMinutes'];
    return RiderFix(
      status: '${j['status'] ?? ''}',
      name: '${p['name'] ?? ''}',
      mobile: '${p['mobile'] ?? ''}',
      lat: dbl(loc['lat']),
      lng: dbl(loc['lng']),
      updatedAt: at == null ? null : DateTime.tryParse('$at')?.toLocal(),
      destLat: dbl(dest['lat']),
      destLng: dbl(dest['lng']),
      etaMinutes: eta is num ? eta.toInt() : null,
      distanceKm: dbl(j['distanceKm']),
    );
  }
}

double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// "3.2 km", "450 m".
String distanceText(double km) => km < 1 ? '${(km * 1000 / 50).round() * 50} m' : '${km.toStringAsFixed(1)} km';
