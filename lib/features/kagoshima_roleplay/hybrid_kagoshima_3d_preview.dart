import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// Interactive photographic 3D preview for Kagoshima-Chuo Station.
/// This is an orbit-camera pilot, not yet a walkable 3D world. The existing
/// 2.5D game remains available with all current movement and quest behavior.
class HybridKagoshima3DPreview extends StatelessWidget {
  const HybridKagoshima3DPreview({super.key});

  /// Flutter asset key used by the mobile asset bundle.
  static const assetPath = 'assets/models/kagoshima_chuo_hybrid.gltf';

  /// URL emitted by Flutter Web for [assetPath].
  ///
  /// model_viewer_plus passes `src` verbatim to the browser. Flutter Web
  /// publishes bundled assets below an `assets/` directory, so the browser
  /// URL intentionally contains `assets/assets/...`; using only the asset
  /// key requests `/assets/models/...` and returns 404 (a white viewer).
  static const webAssetUrl = 'assets/$assetPath';

  static String get modelSrc => kIsWeb ? webAssetUrl : assetPath;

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
          autoRotate: true,
          autoRotateDelay: 2800,
          rotationPerSecond: '3deg',
          interactionPrompt: InteractionPrompt.none,
          cameraControls: true,
          disableZoom: false,
          cameraOrbit: '17deg 70deg 315m',
          cameraTarget: '0m 20m -18m',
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
                'KAGOSHIMA-CHUO · ẢNH THẬT + 3D\nKéo để xoay · chụm để phóng to/thu nhỏ\nẢnh Kagoshima: Nam · bản hybrid, chưa phải Gaussian',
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
