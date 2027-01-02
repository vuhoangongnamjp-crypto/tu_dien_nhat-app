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

  /// Absolute URL emitted by Flutter Web for [assetPath]. Absolute (not
  /// route-relative) plus a cache-busting query so a stale/negative CDN
  /// cache or a deep-link route can never leave the viewer blank white.
  static const webAssetUrl = '/assets/$assetPath?v=20270102-6';

  static String get modelSrc => kIsWeb ? webAssetUrl : assetPath;

  /// Maps the shared game position into the pilot model's local scene.
  ///
  /// The GLTF geometry spans roughly 540 m east-west and 258 m north-south
  /// after its 0.01 node scale. The player camera target is deliberately
  /// bounded to the central walkable forecourt rather than the whole model.
  static String cameraTargetFor(Offset position) {
    final xProgress = (position.dx / 2620).clamp(0.0, 1.0);
    final yProgress = (position.dy / 760).clamp(0.0, 1.0);
    final x = (xProgress - 0.5) * 170;
    final z = -18 + (yProgress - 0.5) * 64;
    return '${x.toStringAsFixed(2)}m 7m ${z.toStringAsFixed(2)}m';
  }

  @override
  Widget build(BuildContext context) => _Hybrid3DPreview(
        modelKey: const Key('kagoshima-hybrid-3d-model'),
        viewerId: 'minami-kagoshima-3d',
        src: modelSrc,
        alt: 'Kagoshima-Chuo Station and AMU Plaza 3D pilot scene',
        banner:
            'KAGOSHIMA-CHUO · ĐI LẠI 3D\nJoystick / WASD / chạm để đi trong cảnh 3D',
        cameraTarget: cameraTargetFor(playerPosition),
        cameraOrbit: '8deg 66deg 62m',
        minCameraOrbit: '-55deg 44deg 34m',
        maxCameraOrbit: '55deg 80deg 125m',
        playerOverlay: playerOverlay,
      );
}

/// Walkable photographic 3D preview for Dazaifu: 日本経済大学 cherry
/// road -> torii -> Taikobashi bridge/pond -> Tenmangu hall, built from
/// Nam's real photos/video frames by the same hybrid method as
/// Kagoshima-Chuo (tools/generate_dazaifu_gltf.py).
class HybridDazaifu3DPreview extends StatelessWidget {
  const HybridDazaifu3DPreview({
    super.key,
    required this.playerPosition,
    required this.playerOverlay,
  });

  /// Player position in the Dazaifu street world (2050 x 760).
  final Offset playerPosition;
  final Widget? playerOverlay;

  static const assetPath = 'assets/models/dazaifu_hybrid.gltf';
  static const webAssetUrl = '/assets/$assetPath?v=20270102-6';
  static String get modelSrc => kIsWeb ? webAssetUrl : assetPath;

  /// West (university) to east (Tenmangu hall) camera travel.
  static String cameraTargetFor(Offset position) {
    final xProgress = (position.dx / 2050).clamp(0.0, 1.0);
    final yProgress = (position.dy / 760).clamp(0.0, 1.0);
    final x = (xProgress - 0.5) * 340;
    final z = 10 + (yProgress - 0.5) * 84;
    return '${x.toStringAsFixed(2)}m 7m ${z.toStringAsFixed(2)}m';
  }

  @override
  Widget build(BuildContext context) => _Hybrid3DPreview(
        modelKey: const Key('dazaifu-hybrid-3d-model'),
        viewerId: 'minami-dazaifu-3d',
        src: modelSrc,
        alt: 'Dazaifu university and Tenmangu shrine 3D hybrid scene',
        banner:
            'DAZAIFU · ĐI LẠI 3D\nTrường 日本経済大学 → 鳥居 → 太鼓橋 → 本殿\nJoystick / WASD / chạm để đi trong cảnh 3D',
        cameraTarget: cameraTargetFor(playerPosition),
        cameraOrbit: '8deg 66deg 78m',
        minCameraOrbit: '-55deg 44deg 40m',
        maxCameraOrbit: '55deg 80deg 155m',
        playerOverlay: playerOverlay,
      );
}

class _Hybrid3DPreview extends StatelessWidget {
  const _Hybrid3DPreview({
    required this.modelKey,
    required this.viewerId,
    required this.src,
    required this.alt,
    required this.banner,
    required this.cameraTarget,
    required this.cameraOrbit,
    required this.minCameraOrbit,
    required this.maxCameraOrbit,
    required this.playerOverlay,
  });
  final Key modelKey;
  final String viewerId;
  final String src;
  final String alt;
  final String banner;
  final String cameraTarget;
  final String cameraOrbit;
  final String minCameraOrbit;
  final String maxCameraOrbit;
  final Widget? playerOverlay;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ModelViewer(
          key: modelKey,
          src: src,
          // Transparent: the 2.5D street/photo scene stays painted
          // underneath, so a slow/failed model load can never leave
          // an empty sky-blue frame (Nam's iMac screenshot).
          backgroundColor: const Color(0xFFA9CFE8),
          loading: Loading.eager,
          alt: alt,
          ar: false,
          // Disable idle auto-rotation: the shared player camera now follows
          // joystick / keyboard / tap-to-move input.
          autoRotate: false,
          interactionPrompt: InteractionPrompt.none,
          cameraControls: true,
          disableZoom: false,
          cameraOrbit: cameraOrbit,
          // Camera must track the walking player immediately, not lag
          // behind with model-viewer's slow default interpolation.
          interpolationDecay: 240,
          cameraTarget: cameraTarget,
          minCameraOrbit: minCameraOrbit,
          maxCameraOrbit: maxCameraOrbit,
          fieldOfView: '32deg',
          minFieldOfView: '24deg',
          maxFieldOfView: '42deg',
          exposure: 1.12,
          // Real-time shadows are the priciest part on phones/Facebook
          // webview; the models already carry baked shading.
          shadowIntensity: 0,
          id: viewerId,
          // Never a blank white screen while the ~1 MB model downloads
          // (or if WebGL/the network fails): a poster with a loading
          // message stays up until the scene actually reveals.
          innerModelViewerHtml: '<div slot="poster" class="minami-3d-poster">'
              '<div class="minami-3d-poster-title">MINAMI 3D</div>'
              '<div class="minami-3d-poster-text">Đang tải cảnh 3D… Nếu lâu quá, tắt/bật lại nút 3D nhé.</div>'
              '</div>'
              '<div slot="progress-bar" class="minami-3d-progress">'
              '<div class="minami-3d-progress-bar"></div></div>',
          relatedCss: '#$viewerId{touch-action:none}'
              '.minami-3d-poster{position:absolute;inset:0;'
              'display:flex;flex-direction:column;align-items:center;'
              'justify-content:center;gap:8px;'
              'background:linear-gradient(180deg,#a9cfe8,#e8f3e4);'
              'color:#7a2e35;font-family:sans-serif;text-align:center}'
              '.minami-3d-poster-title{font-size:28px;font-weight:800}'
              '.minami-3d-poster-text{font-size:15px;font-weight:600}'
              '.minami-3d-progress{position:absolute;left:0;right:0;'
              'bottom:0;height:6px;background:rgba(255,255,255,.45)}'
              '.minami-3d-progress-bar{height:100%;width:40%;'
              'background:#c22e24;animation:minami3dslide 1.2s infinite alternate}'
              '@keyframes minami3dslide{from{margin-left:0}to{margin-left:60%}}',
        ),
        if (playerOverlay != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: IgnorePointer(
              child: Center(child: playerOverlay),
            ),
          ),
        Positioned(
          left: 10,
          top: 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              child: Text(
                banner,
                style: const TextStyle(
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
