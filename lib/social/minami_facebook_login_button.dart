import 'package:material_ui/material_ui.dart';

/// Prominent Facebook OAuth entry point.
///
/// Facebook login is the in-app-browser-safe alternative to Google OAuth,
/// so it must never be hidden behind a secondary dialog on mobile.
class MinamiFacebookLoginButton extends StatelessWidget {
  const MinamiFacebookLoginButton({
    super.key,
    required this.onPressed,
    this.loading = false,
  });

  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const Key('minami-facebook-login-button'),
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1877F2),
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              const Color(0xFF1877F2).withValues(alpha: .55),
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.facebook, size: 24),
        label: Text(
          loading ? 'Đang kết nối Facebook...' : 'Đăng nhập Facebook',
          maxLines: 1,
          softWrap: false,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
