import 'dart:math' as math;

/// A WGS84 geographic position in decimal degrees.
class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

/// A local metric position relative to a scene origin.
///
/// East is positive X and north is positive Z. The local tangent-plane
/// approximation is intended for compact game scenes, not long-distance
/// navigation or survey-grade geodesy.
class LocalWorldPosition {
  const LocalWorldPosition({required this.eastMeters, required this.northMeters});

  final double eastMeters;
  final double northMeters;
}

/// Converts geographic positions into a compact local metric game space.
class HybridWorldCoordinateFrame {
  HybridWorldCoordinateFrame({
    required this.origin,
    this.earthRadiusMeters = 6378137.0,
    this.metersPerGameUnit = 1.0,
  }) {
    if (!origin.isValid) {
      throw ArgumentError.value(origin, 'origin', 'Must be a valid WGS84 point.');
    }
    if (!earthRadiusMeters.isFinite || earthRadiusMeters <= 0) {
      throw ArgumentError.value(earthRadiusMeters, 'earthRadiusMeters');
    }
    if (!metersPerGameUnit.isFinite || metersPerGameUnit <= 0) {
      throw ArgumentError.value(metersPerGameUnit, 'metersPerGameUnit');
    }
  }

  final GeoPoint origin;
  final double earthRadiusMeters;
  final double metersPerGameUnit;

  double get _originLatitudeRadians => origin.latitude * math.pi / 180;

  /// Projects a WGS84 point into game units (east X, north Z).
  LocalWorldPosition project(GeoPoint point) {
    if (!point.isValid) {
      throw ArgumentError.value(point, 'point', 'Must be a valid WGS84 point.');
    }

    var deltaLongitude = point.longitude - origin.longitude;
    if (deltaLongitude > 180) deltaLongitude -= 360;
    if (deltaLongitude < -180) deltaLongitude += 360;

    final latitudeRadians = point.latitude * math.pi / 180;
    final longitudeRadians = deltaLongitude * math.pi / 180;
    final northMeters =
        (latitudeRadians - _originLatitudeRadians) * earthRadiusMeters;
    final eastMeters = longitudeRadians *
        earthRadiusMeters *
        math.cos(_originLatitudeRadians);

    return LocalWorldPosition(
      eastMeters: eastMeters / metersPerGameUnit,
      northMeters: northMeters / metersPerGameUnit,
    );
  }

  /// Converts local game units back to WGS84 (approximate inverse).
  GeoPoint unproject(LocalWorldPosition position) {
    final northMeters = position.northMeters * metersPerGameUnit;
    final eastMeters = position.eastMeters * metersPerGameUnit;
    final latitudeRadians =
        _originLatitudeRadians + northMeters / earthRadiusMeters;
    final cosine = math.cos(_originLatitudeRadians);
    if (cosine.abs() < 1e-10) {
      throw StateError('Local longitude projection is undefined at the poles.');
    }
    final longitudeRadians =
        origin.longitude * math.pi / 180 + eastMeters / (earthRadiusMeters * cosine);

    var longitude = longitudeRadians * 180 / math.pi;
    while (longitude > 180) {
      longitude -= 360;
    }
    while (longitude < -180) {
      longitude += 360;
    }

    return GeoPoint(
      latitude: latitudeRadians * 180 / math.pi,
      longitude: longitude,
    );
  }
}
