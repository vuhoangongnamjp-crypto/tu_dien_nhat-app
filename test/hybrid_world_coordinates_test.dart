import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/hybrid_world_coordinates.dart';

void main() {
  group('HybridWorldCoordinateFrame', () {
    const origin = GeoPoint(latitude: 31.5830, longitude: 130.5410);

    test('origin projects to local zero', () {
      final frame = HybridWorldCoordinateFrame(origin: origin);
      final local = frame.project(origin);
      expect(local.eastMeters, closeTo(0, 1e-9));
      expect(local.northMeters, closeTo(0, 1e-9));
    });

    test('round trips a nearby point', () {
      final frame = HybridWorldCoordinateFrame(
        origin: origin,
        metersPerGameUnit: 2,
      );
      const point = GeoPoint(latitude: 31.5841, longitude: 130.5432);
      final restored = frame.unproject(frame.project(point));
      expect(restored.latitude, closeTo(point.latitude, 1e-9));
      expect(restored.longitude, closeTo(point.longitude, 1e-9));
    });

    test('uses shortest path across the antimeridian', () {
      final frame = HybridWorldCoordinateFrame(
        origin: const GeoPoint(latitude: 0, longitude: 179.9),
      );
      final local = frame.project(
        const GeoPoint(latitude: 0, longitude: -179.9),
      );
      expect(local.eastMeters, greaterThan(20000));
      expect(local.eastMeters, lessThan(23000));
    });

    test('rejects invalid coordinates and scale', () {
      expect(
        () => HybridWorldCoordinateFrame(
          origin: const GeoPoint(latitude: 91, longitude: 0),
        ),
        throwsArgumentError,
      );
      expect(
        () => HybridWorldCoordinateFrame(
          origin: origin,
          metersPerGameUnit: 0,
        ),
        throwsArgumentError,
      );
      final frame = HybridWorldCoordinateFrame(origin: origin);
      expect(
        () => frame.project(const GeoPoint(latitude: 0, longitude: 181)),
        throwsArgumentError,
      );
    });
  });
}
