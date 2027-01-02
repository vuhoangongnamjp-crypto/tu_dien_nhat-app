import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/hybrid_kagoshima_3d_preview.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/roleplay_world.dart';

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

  test('Dazaifu hybrid is self-contained glTF from Nam photos', () async {
    final decoded = jsonDecode(
      await rootBundle.loadString(HybridDazaifu3DPreview.assetPath),
    ) as Map<String, dynamic>;
    expect((decoded['asset'] as Map)['version'], '2.0');
    expect((decoded['images'] as List).length, greaterThanOrEqualTo(10));
    expect((decoded['extras'] as Map)['notGaussianSplatting'], isTrue);
    expect(HybridDazaifu3DPreview.webAssetUrl,
        'assets/assets/models/dazaifu_hybrid.gltf');
    expect(HybridDazaifu3DPreview.cameraTargetFor(const Offset(1025, 380)),
        '0.00m 16m 10.00m');
    expect(HybridDazaifu3DPreview.cameraTargetFor(const Offset(0, 760)),
        '-150.00m 16m 30.00m');
  });

  test('asset URL normalization prevents accidental repeated asset prefixes', () {
    expect(
      MinamiRpgAssetPath.assetKey('assets/models/sample.gltf'),
      'assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.assetKey('assets/assets/models/sample.gltf'),
      'assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.webBundleUrl('assets/assets/models/sample.gltf'),
      'assets/assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.webBundleUrl('/models/sample.gltf'),
      'assets/assets/models/sample.gltf',
    );
  });

  test('Dazaifu glTF embeds geometry and textures without sidecar paths', () async {
    final decoded = jsonDecode(
      await rootBundle.loadString(HybridDazaifu3DPreview.assetPath),
    ) as Map<String, dynamic>;
    final buffers = (decoded['buffers'] as List).cast<Map<String, dynamic>>();
    expect(buffers, hasLength(1));
    expect(
      buffers.single['uri'],
      startsWith('data:application/octet-stream;base64,'),
    );
    final images = (decoded['images'] as List).cast<Map<String, dynamic>>();
    expect(images, isNotEmpty);
    for (final image in images) {
      expect(image['uri'], startsWith('data:image/jpeg;base64,'));
    }
  });

  test('shared lightweight world engine handles doors, collision and NPC range', () {
    final engine = WorldEngine(
      scenes: {
        'street': buildStreetScene(),
        'combini': buildInteriorScene('combini', 'Cửa hàng tiện lợi'),
      },
    );
    engine.teleport('street', streetDoorSpawn('combini'));
    Door? entered;
    for (var i = 0; i < 90 && entered == null; i++) {
      entered = engine.update(1 / 60, const Vec(0, -1));
    }
    expect(entered?.toSceneId, 'combini');
    expect(engine.player.sceneId, 'combini');

    final shelf = engine.scene.obstacles.first;
    engine.teleport(
      'combini',
      Vec(shelf.left - PlayerState.radius - 30, shelf.center.y),
    );
    final startX = engine.player.position.x;
    for (var i = 0; i < 90; i++) {
      engine.update(1 / 60, const Vec(1, 0));
    }
    expect(engine.player.position.x, greaterThan(startX));
    expect(
      engine.player.position.x,
      lessThan(shelf.left),
      reason: 'the existing player body must not pass through the shelf',
    );

    engine.teleport('combini', const Vec(670, 210));
    expect(engine.nearbyNpc(range: 120), isNotNull);
  });

  test('asset URL normalization prevents accidental repeated asset prefixes', () {
    expect(
      MinamiRpgAssetPath.assetKey('assets/models/sample.gltf'),
      'assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.assetKey('assets/assets/models/sample.gltf'),
      'assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.webBundleUrl('assets/assets/models/sample.gltf'),
      'assets/assets/models/sample.gltf',
    );
    expect(
      MinamiRpgAssetPath.webBundleUrl('/models/sample.gltf'),
      'assets/assets/models/sample.gltf',
    );
  });

  test('Dazaifu glTF embeds geometry and textures without sidecar paths', () async {
    final decoded = jsonDecode(
      await rootBundle.loadString(HybridDazaifu3DPreview.assetPath),
    ) as Map<String, dynamic>;
    final buffers = (decoded['buffers'] as List).cast<Map<String, dynamic>>();
    expect(buffers, hasLength(1));
    expect(
      buffers.single['uri'],
      startsWith('data:application/octet-stream;base64,'),
    );
    final images = (decoded['images'] as List).cast<Map<String, dynamic>>();
    expect(images, isNotEmpty);
    for (final image in images) {
      expect(image['uri'], startsWith('data:image/jpeg;base64,'));
    }
  });

  test('shared lightweight world engine handles doors, collision and NPC range', () {
    final engine = WorldEngine(
      scenes: {
        'street': buildStreetScene(),
        'combini': buildInteriorScene('combini', 'Cửa hàng tiện lợi'),
      },
    );
    engine.teleport('street', streetDoorSpawn('combini'));
    Door? entered;
    for (var i = 0; i < 90 && entered == null; i++) {
      entered = engine.update(1 / 60, const Vec(0, -1));
    }
    expect(entered?.toSceneId, 'combini');
    expect(engine.player.sceneId, 'combini');

    final shelf = engine.scene.obstacles.first;
    engine.teleport(
      'combini',
      Vec(shelf.left - PlayerState.radius - 30, shelf.center.y),
    );
    final startX = engine.player.position.x;
    for (var i = 0; i < 90; i++) {
      engine.update(1 / 60, const Vec(1, 0));
    }
    expect(engine.player.position.x, greaterThan(startX));
    expect(
      engine.player.position.x,
      lessThan(shelf.left),
      reason: 'the existing player body must not pass through the shelf',
    );

    engine.teleport('combini', const Vec(670, 210));
    expect(engine.nearbyNpc(range: 120), isNotNull);
  });

  test('joystick shaping: deadzone, analog ease, full speed', () {
    expect(shapeJoystickInput(const Vec(0.05, 0.05)).length, 0);
    final half = shapeJoystickInput(const Vec(0.56, 0));
    expect(half.x, greaterThan(0.3));
    expect(half.x, lessThan(0.56)); // eased: gentle walk
    expect(shapeJoystickInput(const Vec(1, 0)).x, closeTo(1, 1e-9));
    final diag = shapeJoystickInput(const Vec(2, 2));
    expect(diag.length, closeTo(1, 1e-9));
    expect(diag.x, closeTo(diag.y, 1e-9)); // direction preserved
  });
}
