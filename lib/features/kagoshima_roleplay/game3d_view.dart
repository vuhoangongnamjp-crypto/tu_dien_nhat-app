/// Host widget for the Three.js gameplay runtime (web) with a plain
/// placeholder elsewhere. The runtime mounts into #minami-game3d-host.
library;

import 'game3d_view_stub.dart'
    if (dart.library.js_interop) 'game3d_view_web.dart' as platform;
import 'package:material_ui/material_ui.dart';

class ThreeGame3dView extends StatelessWidget {
  const ThreeGame3dView({
    super.key,
    required this.city,
    required this.modelUrl,
    required this.startU,
    required this.startV,
    required this.playerName,
  });

  final String city;
  final String modelUrl;
  final double startU;
  final double startV;
  final String playerName;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          platform.buildGame3dHost(city, modelUrl, startU, startV),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Text(
                  city == 'dazaifu'
                      ? 'DAZAIFU · ĐI LẠI 3D\nTrường 日本経済大学 → 鳥居 → 太鼓橋 → 本殿\nJoystick / WASD / chạm để đi'
                      : 'KAGOSHIMA-CHUO · ĐI LẠI 3D\nJoystick / WASD / chạm để đi trong cảnh 3D',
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
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: Text(
                      playerName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}
