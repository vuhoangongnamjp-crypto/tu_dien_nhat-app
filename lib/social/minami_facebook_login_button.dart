import 'package:material_ui/material_ui.dart';

import 'minami_auth_config.dart';
import '../services/minami_ui_copy.dart';

/// Facebook OAuth entry point.
///
/// While [minamiFacebookLoginEnabled] is false (Meta app not yet approved
/// for ordinary users) this renders a muted "sắp mở" button that explains
/// the situation instead of launching an OAuth flow that would fail.
/// The OAuth callback stays wired so flipping the flag re-enables it.
class MinamiFacebookLoginButton extends StatelessWidget {
  const MinamiFacebookLoginButton({
    super.key,
    required this.onPressed,
    this.loading = false,
    this.enabled = minamiFacebookLoginEnabled,
    this.onDark = false,
  });

  final VoidCallback? onPressed;
  final bool loading;

  /// Override for tests / future rollout; defaults to the build flag.
  final bool enabled;

  /// Muted "sắp mở" styling on dark hero backgrounds.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const Key('minami-facebook-login-button'),
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(minamiTr(minamiFacebookLoginComingSoonMessage)),
                duration: Duration(seconds: 6),
              ),
            );
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: onDark ? Colors.white70 : const Color(0xFF6B7A85),
            side: BorderSide(
              color: onDark ? Colors.white54 : const Color(0xFFB9C6CE),
            ),
            minimumSize: const Size.fromHeight(50),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.facebook, size: 22),
          label: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              minamiTr(minamiFacebookLoginComingSoonLabel),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }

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
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            loading ? 'Đang kết nối Facebook...' : 'Đăng nhập Facebook',
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}
