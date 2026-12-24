import 'dart:html' as html;

/// Detect only social-app embedded browsers; ordinary Safari/Chrome stay untouched.
bool get isFacebookInAppBrowser {
  try {
    final ua = html.window.navigator.userAgent;
    return RegExp(r'FBAN|FBAV|Instagram', caseSensitive: false).hasMatch(ua);
  } catch (_) {
    return false;
  }
}
