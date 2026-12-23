import 'dart:math' as math;

/// Pure-Dart geohash encoding, prefix bounds, and Haversine distance utility.
/// Zero external packages required; works across Android, iOS, Web & Desktop.
class GeoService {
  const GeoService._();

  static const String _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';
  static const double _earthRadiusKm = 6371.0;

  /// Encodes `(lat, lng)` into a base32 geohash of [precision] characters.
  static String encode(double lat, double lng, {int precision = 7}) {
    var minLat = -90.0;
    var maxLat = 90.0;
    var minLng = -180.0;
    var maxLng = 180.0;
    var evenBit = true;
    var bit = 0;
    var idx = 0;
    final buffer = StringBuffer();

    while (buffer.length < precision) {
      if (evenBit) {
        final mid = (minLng + maxLng) / 2;
        if (lng >= mid) {
          idx = (idx << 1) | 1;
          minLng = mid;
        } else {
          idx = idx << 1;
          maxLng = mid;
        }
      } else {
        final mid = (minLat + maxLat) / 2;
        if (lat >= mid) {
          idx = (idx << 1) | 1;
          minLat = mid;
        } else {
          idx = idx << 1;
          maxLat = mid;
        }
      }
      evenBit = !evenBit;
      bit++;
      if (bit == 5) {
        buffer.write(_base32[idx]);
        bit = 0;
        idx = 0;
      }
    }
    return buffer.toString();
  }

  /// Picks an appropriate geohash prefix length for a search radius in km.
  static int precisionForRadiusKm(double radiusKm) {
    if (radiusKm <= 2.5) return 6;
    if (radiusKm <= 20) return 5;
    if (radiusKm <= 80) return 4;
    if (radiusKm <= 300) return 3;
    return 2;
  }

  /// Returns a Firestore prefix range `[start, end)` around `(lat, lng)`
  /// for the requested [radiusKm].
  static ({String start, String end}) prefixBounds(
    double lat,
    double lng,
    double radiusKm,
  ) {
    final p = precisionForRadiusKm(radiusKm);
    final hash = encode(lat, lng, precision: p);
    return (start: hash, end: '$hash\uf8ff');
  }

  /// Computes great-circle distance in kilometers using the Haversine formula.
  static double distanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _toRad(double deg) => deg * (math.pi / 180.0);

  static String formatDistance(double km) {
    if (km < 1.0) return '${(km * 1000).round()} m';
    if (km < 10.0) return '${km.toStringAsFixed(1)} km';
    return '${km.round()} km';
  }
}

/// Optional user location coordinates stored in memory for Nearby ranking.
class UserGeoLocation {
  const UserGeoLocation({
    required this.lat,
    required this.lng,
    this.label = '',
  });

  final double lat;
  final double lng;
  final String label;
}
