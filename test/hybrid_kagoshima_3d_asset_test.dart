import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/hybrid_kagoshima_3d_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Kagoshima-Chuo pilot is a self-contained glTF 2.0 scene', () async {
    final decoded = jsonDecode(
      await rootBundle.loadString('assets/models/kagoshima_chuo_hybrid.gltf'),
    ) as Map<String, dynamic>;

    expect((decoded['asset'] as Map<String, dynamic>)['version'], '2.0');
    expect(decoded['scenes'], isNotEmpty);
    expect((decoded['nodes'] as List).length, greaterThanOrEqualTo(12));
    expect((decoded['meshes'] as List).length, greaterThanOrEqualTo(12));
    expect((decoded['materials'] as List).length, greaterThanOrEqualTo(12));

    final buffers = (decoded['buffers'] as List).cast<Map<String, dynamic>>();
    expect(buffers, hasLength(1));
    final byteLength = buffers.single['byteLength'] as int;
    expect(byteLength, greaterThan(100000));
    expect(
      buffers.single['uri'],
      startsWith('data:application/octet-stream;base64,'),
    );

    final images = (decoded['images'] as List).cast<Map<String, dynamic>>();
    expect(images.length, greaterThanOrEqualTo(10));
    for (final image in images) {
      expect(image['uri'], startsWith('data:image/jpeg;base64,'));
    }
    expect((decoded['extras'] as Map<String, dynamic>)['notGaussianSplatting'], isTrue);

    final views =
        (decoded['bufferViews'] as List).cast<Map<String, dynamic>>();
    for (final view in views) {
      final start = (view['byteOffset'] as int?) ?? 0;
      expect(start + (view['byteLength'] as int), lessThanOrEqualTo(byteLength));
      expect(start % 4, 0, reason: 'glTF buffer views must be 4-byte aligned');
    }

    final accessors =
        (decoded['accessors'] as List).cast<Map<String, dynamic>>();
    for (final accessor in accessors) {
      expect(accessor['bufferView'] as int, inInclusiveRange(0, views.length - 1));
      expect(accessor['count'] as int, greaterThan(0));
    }
  });

  test('hybrid player camera follows the shared game position', () {
    expect(
      HybridKagoshima3DPreview.cameraTargetFor(const Offset(1310, 380)),
      '0.00m 20m -18.00m',
    );
    expect(
      HybridKagoshima3DPreview.cameraTargetFor(const Offset(0, 0)),
      '-27.00m 20m -30.90m',
    );
    expect(
      HybridKagoshima3DPreview.cameraTargetFor(const Offset(2620, 760)),
      '27.00m 20m -5.10m',
    );
  });

  test('web model URL matches Flutter Web bundled asset output', () {
    expect(
      HybridKagoshima3DPreview.assetPath,
      'assets/models/kagoshima_chuo_hybrid.gltf',
    );
    expect(
      HybridKagoshima3DPreview.webAssetUrl,
      'assets/assets/models/kagoshima_chuo_hybrid.gltf',
    );
  });
}
