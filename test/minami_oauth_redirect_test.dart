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

    test('normalizes a deep feature URL to the app root', () {
      final source = Uri.parse(
        'https://tudien.nhatnguminami.online/chinese-lessons?level=3',
      );

      final redirect = SupabaseSocialService.webOAuthRedirectUri(source);

      expect(redirect.toString(), 'https://tudien.nhatnguminami.online/');
    });
  });
}
