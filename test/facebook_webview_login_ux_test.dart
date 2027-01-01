import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tu_dien_nhat/social/minami_browser_info.dart';
import 'package:tu_dien_nhat/social/minami_facebook_login_button.dart';
import 'package:tu_dien_nhat/social/supabase_social_service.dart';

void main() {
  testWidgets('Facebook login is prominent and Google label fits 320px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var facebookTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.search_rounded, size: 20),
                        label:
                            const Text('Tra từ', maxLines: 1, softWrap: false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                        label:
                            const Text('Google', maxLines: 1, softWrap: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MinamiFacebookLoginButton(
                  onPressed: () => facebookTaps++,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Đăng nhập Facebook'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('minami-facebook-login-button')));
    expect(facebookTaps, 1);
  });

  test('in-app guidance points to the visible Facebook button', () {
    expect(minamiInAppGoogleLoginGuidance, contains('Đăng nhập Facebook'));
    expect(minamiInAppGoogleLoginGuidance, contains('màu xanh'));
  });

  test('disabled Facebook provider gets a clear fallback message', () {
    final message = SupabaseSocialService.friendlyOAuthError(
      OAuthProvider.facebook,
      Exception('Unsupported provider: provider is not enabled'),
    );
    expect(message, contains('chưa được bật'));
    expect(message, contains('học thử miễn phí'));
    expect(message, contains('Safari/Chrome'));
  });

  test('OAuth callback errors are surfaced after redirect', () {
    final message = SupabaseSocialService.oauthCallbackErrorMessage(
      Uri.parse(
        'https://tudien.nhatnguminami.online/?error=server_error'
        '&error_description=Facebook+provider+is+not+enabled',
      ),
    );
    expect(message, contains('Đăng nhập Facebook chưa được bật'));
  });
}
