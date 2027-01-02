/// Non-web fallback: native apps do not use social-network webviews here.
const bool isMinamiSocialInAppBrowser = false;

/// Fallback shown only if Google OAuth actually fails inside a social
/// in-app browser (e.g. disallowed_useragent). Google is NOT hard-blocked
/// by user-agent: many Facebook/iOS sessions pass, so learners may try it
/// first and fall back to email login right here.
const String minamiInAppGoogleLoginGuidance =
    'Google không cho đăng nhập trong trình duyệt nhúng của Facebook/Instagram. '
    'Bạn vẫn dùng được tra từ, học bài, thi thử bằng lái và hướng dẫn đời sống ngay tại đây. '
    'Đăng nhập Facebook sắp mở; hiện tại hãy đăng nhập bằng Email ngay tại đây, hoặc nhấn dấu ⋯ rồi chọn “Mở trong Safari/Chrome” để đăng nhập Google.';
