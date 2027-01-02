import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'game3d_bridge.dart';

bool _registered = false;

Widget buildGame3dHost(
    String city, String modelUrl, double startU, double startV) {
  if (!_registered) {
    _registered = true;
    ui_web.platformViewRegistry.registerViewFactory(
      'minami-game3d-host-view',
      (int viewId) {
        final el = web.document.createElement('div') as web.HTMLDivElement;
        el.id = 'minami-game3d-host';
        el.style.position = 'relative';
        el.style.width = '100%';
        el.style.height = '100%';
        el.style.overflow = 'hidden';
        el.style.touchAction = 'none';
        return el;
      },
    );
  }
  // Mount after the platform view is in the DOM; the JS runtime
  // no-ops when the same scene is already running.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    game3dMount(city, modelUrl, startU, startV);
  });
  return const HtmlElementView(viewType: 'minami-game3d-host-view');
}
