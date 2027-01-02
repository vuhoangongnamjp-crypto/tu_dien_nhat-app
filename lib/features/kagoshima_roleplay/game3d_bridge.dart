/// Bridge to the lightweight Three.js gameplay runtime
/// (web/minami_game3d.js). model-viewer stays as fallback; this runtime
/// owns character movement + follow camera in its own rAF loop so
/// Flutter never setStates at 60fps.
library;

import 'game3d_bridge_stub.dart'
    if (dart.library.js_interop) 'game3d_bridge_web.dart' as platform;

/// Feature flag: flip to false to roll back to model-viewer hybrid 3D.
const bool kUseThreeJsGame3d = true;

typedef Game3dState = ({
  double u,
  double v,
  double fps,
  bool moving,
  bool ready,
  String error,
});

bool game3dSupported() => platform.game3dSupported();
void game3dMount(String city, String modelUrl, double u, double v) =>
    platform.game3dMount(city, modelUrl, u, v);
void game3dSetInput(double x, double y) => platform.game3dSetInput(x, y);
void game3dSetTarget(double u, double v) => platform.game3dSetTarget(u, v);
Game3dState? game3dState() => platform.game3dState();
void game3dDispose() => platform.game3dDispose();
