/// Cờ bật đăng nhập Facebook cho người dùng thường.
///
/// Meta app "Nhật Ngữ MINAMI" chưa xác minh doanh nghiệp / chưa qua xét
/// duyệt quyền email + public_profile nên người dùng Facebook thông thường
/// chưa đăng nhập được (chỉ tài khoản quản trị vào được). Tạm tắt nút
/// Facebook nổi bật để người dùng không bấm vào lỗi; Google/Email là cách
/// đăng nhập chính hiện tại.
///
/// Khi Meta duyệt xong, bật lại bằng cách build với
/// `--dart-define=MINAMI_FACEBOOK_LOGIN_ENABLED=true`
/// (code OAuth Facebook vẫn giữ nguyên).
const bool minamiFacebookLoginEnabled = bool.fromEnvironment(
  'MINAMI_FACEBOOK_LOGIN_ENABLED',
  defaultValue: false,
);

const String minamiFacebookLoginComingSoonLabel = 'Đăng nhập Facebook (sắp mở)';

const String minamiFacebookLoginComingSoonMessage =
    'Đăng nhập Facebook sắp mở. Hiện tại bạn hãy đăng nhập bằng Google hoặc Email nhé.';
