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

/// Guidance shown when Google login is tapped inside a social in-app
/// browser. Google blocks OAuth in embedded webviews
/// (disallowed_useragent), so this cannot be fixed in code; email or
/// Facebook login still work inside the webview, and every non-login
/// feature works without leaving Facebook.
const String minamiInAppGoogleLoginGuidance =
    'Google không cho đăng nhập trong trình duyệt nhúng của Facebook/Instagram. '
    'Bạn vẫn dùng được tra từ, học bài, thi thử bằng lái và hướng dẫn đời sống ngay tại đây. '
    'Để đăng nhập ngay tại đây, hãy bấm nút “Đăng nhập Facebook” màu xanh. Muốn dùng Google/Email, nhấn dấu ⋯ rồi chọn “Mở trong Safari/Chrome”.';
