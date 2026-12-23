import 'dart:html' as html;

/// Facebook's iOS and Android in-app browsers expose these user-agent tokens.
/// Keep the check narrow: ordinary Safari/Chrome must not be classified as FB.
bool get isFacebookInAppBrowser {
  final ua = html.window.navigator.userAgent.toUpperCase();
  return ua.contains('FBAN') || ua.contains('FBAV') || ua.contains('FBIOS');
}
