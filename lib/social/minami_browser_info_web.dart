import 'dart:html' as html;

/// Detect social-network embedded browsers that commonly block Google OAuth.
final bool isMinamiSocialInAppBrowser = () {
  final userAgent = html.window.navigator.userAgent.toLowerCase();
  return userAgent.contains('fban') ||
      userAgent.contains('fbav') ||
      userAgent.contains('fb4a') ||
      userAgent.contains('fb_iab') ||
      userAgent.contains('instagram') ||
      userAgent.contains('messenger');
}();
