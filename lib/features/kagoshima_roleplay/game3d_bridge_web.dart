import 'dart:js_interop';

import 'game3d_bridge.dart';

@JS('MinamiGame3D')
external _MinamiGame3D? get _runtime;

@JS()
extension type _MinamiGame3D._(JSObject _) implements JSObject {
  external void mount(String city, String modelUrl, double u, double v);
  external void setInput(double x, double y);
  external void setTarget(double u, double v);
  external void dispose();
  external _State get state;
}

@JS()
extension type _State._(JSObject _) implements JSObject {
  external double get u;
  external double get v;
  external double get fps;
  external bool get moving;
  external bool get ready;
  external String get error;
}

bool game3dSupported() {
  try {
    return _runtime != null;
  } catch (_) {
    return false;
  }
}

void game3dMount(String city, String modelUrl, double u, double v) {
  try {
    _runtime?.mount(city, modelUrl, u, v);
  } catch (_) {}
}

void game3dSetInput(double x, double y) {
  try {
    _runtime?.setInput(x, y);
  } catch (_) {}
}

void game3dSetTarget(double u, double v) {
  try {
    _runtime?.setTarget(u, v);
  } catch (_) {}
}

Game3dState? game3dState() {
  try {
    final s = _runtime?.state;
    if (s == null) return null;
    return (
      u: s.u,
      v: s.v,
      fps: s.fps,
      moving: s.moving,
      ready: s.ready,
      error: s.error,
    );
  } catch (_) {
    return null;
  }
}

void game3dDispose() {
  try {
    _runtime?.dispose();
  } catch (_) {}
}
