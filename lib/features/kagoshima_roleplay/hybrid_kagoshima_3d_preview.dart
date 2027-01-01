import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// Walkable photographic 3D preview for Kagoshima-Chuo Station.
///
/// The existing WorldEngine remains the single source of player movement.
/// Its position drives the model-viewer camera target, while the existing
/// third-person character presentation is layered over the 3D scene. This
/// keeps joystick, keyboard and tap-to-move behavior shared with 2.5D.
class HybridKagoshima3DPreview extends StatelessWidget {
  const HybridKagoshima3DPreview({
    super.key,
    required this.playerPosition,
    required this.playerOverlay,
  });

  /// Player position in the existing Kagoshima 2.5D world (2620 × 760).
  final Offset playerPosition;

  /// Existing player figure, rendered above the 3D scene.
  final Widget? playerOverlay;

  /// Flutter asset key used by the mobile asset bundle.
  static const assetPath = 'assets/models/kagoshima_chuo_hybrid.gltf';

  /// URL emitted by Flutter Web for [assetPath].
  static const webAssetUrl = 'assets/$assetPath';

  static String get modelSrc => kIsWeb ? webAssetUrl : assetPath;

  /// Maps the shared game position into the pilot model's local scene.
  ///
  /// The GLTF geometry spans roughly 540 m east-west and 258 m north-south
  /// after its 0.01 node scale. The player camera target is deliberately
  /// bounded to the central walkable forecourt rather than the whole model.
  static String cameraTargetFor(Offset position) {
    final xProgress = (position.dx / 2620).clamp(0.0, 1.0);
    final yProgress = (position.dy / 760).clamp(0.0, 1.0);
    final x = (xProgress - 0.5) * 54;
    final z = -18 + (yProgress - 0.5) * 25.8;
    return '${x.toStringAsFixed(2)}m 20m ${z.toStringAsFixed(2)}m';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ModelViewer(
          key: const Key('kagoshima-hybrid-3d-model'),
          src: modelSrc,
          backgroundColor: const Color(0xFFDCECF5),
          loading: Loading.eager,
          alt: 'Kagoshima-Chuo Station and AMU Plaza 3D pilot scene',
          ar: false,
          // Disable idle auto-rotation: the shared player camera now follows
          // joystick / keyboard / tap-to-move input.
          autoRotate: false,
          interactionPrompt: InteractionPrompt.none,
          cameraControls: true,
          disableZoom: false,
          cameraOrbit: '17deg 70deg 315m',
          cameraTarget: cameraTargetFor(playerPosition),
          minCameraOrbit: '-48deg 48deg 170m',
          maxCameraOrbit: '48deg 82deg 430m',
          fieldOfView: '32deg',
          minFieldOfView: '24deg',
          maxFieldOfView: '42deg',
          environmentImage: 'neutral',
          exposure: 1.12,
          shadowIntensity: 0.85,
          shadowSoftness: 0.8,
        ),
        if (playerOverlay != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 30,
            child: IgnorePointer(
              child: Center(child: playerOverlay),
            ),
          ),
        Positioned(
          left: 10,
          bottom: 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Text(
                'KAGOSHIMA-CHUO · HYBRID 3D\nJoystick / WASD để đi · kéo để xoay camera\nNhân vật dùng chung điều khiển với bản 2.5D',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
