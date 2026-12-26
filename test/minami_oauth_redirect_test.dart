import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/social/supabase_social_service.dart';

void main() {
  group('MINAMI OAuth redirect URL', () {
    test('returns to stable app root without SNS campaign parameters', () {
      final source = Uri.parse(
        'https://tudien.nhatnguminami.online/?fbclid=click-id'
        '&utm_source=facebook&minami_social=1#old-fragment',
      );

      final redirect = SupabaseSocialService.webOAuthRedirectUri(source);

      expect(redirect.origin, source.origin);
      expect(redirect.path, '/');
      expect(redirect.queryParameters, isEmpty);
      expect(redirect.hasFragment, isFalse);
      expect(redirect.toString(), 'https://tudien.nhatnguminami.online/');
    });

    test('recognizes Supabase PKCE callback before returning to home', () {
      final callback = Uri.parse(
        'https://tudien.nhatnguminami.online/?code=oauth-code',
      );
      expect(SupabaseSocialService.isOAuthCallbackUri(callback), isTrue);
    });

    test('recognizes legacy token callback fragments', () {
      final callback = Uri.parse(
        'https://tudien.nhatnguminami.online/#access_token=abc&refresh_token=def',
      );
      expect(SupabaseSocialService.isOAuthCallbackUri(callback), isTrue);
    });

    test('does not treat ordinary Facebook share links as OAuth callbacks', () {
      final shared = Uri.parse(
        'https://tudien.nhatnguminami.online/?fbclid=abc&utm_source=facebook',
      );
      expect(SupabaseSocialService.isOAuthCallbackUri(shared), isFalse);
    });

    test('normalizes a deep feature URL to the app root', () {
      final source = Uri.parse(
        'https://tudien.nhatnguminami.online/chinese-lessons?level=3',
      );

      final redirect = SupabaseSocialService.webOAuthRedirectUri(source);

      expect(redirect.toString(), 'https://tudien.nhatnguminami.online/');
    });
  });
}
