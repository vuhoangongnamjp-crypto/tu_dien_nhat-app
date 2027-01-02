import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/social/supabase_social_service.dart';
import 'package:tu_dien_nhat/screens/minami_home_shell.dart';
import 'package:tu_dien_nhat/social/japanese_social_hub.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    // Initialize outside fake-async so Supabase's auto-refresh timer is a
    // real timer, not a pending fake timer in the widget tests.
    await SupabaseSocialService.initialize();
  });

  testWidgets(
      'homepage shows prominent Community, Nearby and Chat entries at 320px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MinamiHomeShell()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Hero: Google là nút đăng nhập chính nổi nhất, Email phụ, Facebook "sắp mở".
    expect(find.byKey(const Key('home-google-login-button')), findsOneWidget);
    expect(find.text('Đăng nhập Google — không cần tạo tài khoản'), findsWidgets);
    expect(find.text('Đăng nhập Facebook (sắp mở)'), findsOneWidget);
    expect(find.byKey(const Key('home-email-login-button')), findsOneWidget);

    final card = find.byKey(const Key('home-community-card'));
    await tester.scrollUntilVisible(card, 300);
    await tester.pump();

    expect(card, findsOneWidget);
    expect(find.text('Cộng đồng MINAMI'), findsWidgets);
    expect(find.byKey(const Key('home-community-open-button')), findsOneWidget);
    expect(
        find.byKey(const Key('home-community-nearby-button')), findsOneWidget);
    expect(find.byKey(const Key('home-community-chat-button')), findsOneWidget);
    expect(find.text('Tìm quanh đây'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chat entry opens community chat tab with login guidance',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MinamiHomeShell()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final chatButton = find.byKey(const Key('home-community-chat-button'));
    await tester.scrollUntilVisible(chatButton, 300);
    await tester.ensureVisible(chatButton);
    await tester.pump();
    await tester.tap(chatButton);
    await tester.pumpAndSettle();

    expect(find.byType(JapaneseSocialHub), findsOneWidget);
    expect(find.text('Tin nhắn'), findsOneWidget);
    // Chưa đăng nhập trong test: phải thấy hướng dẫn đăng nhập rõ ràng.
    expect(find.text('Đăng nhập để chat với bạn học'), findsOneWidget);
    expect(find.text('Đăng nhập Google — không cần tạo tài khoản'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nearby entry opens community nearby tab', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MinamiHomeShell()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final nearbyButton = find.byKey(const Key('home-community-nearby-button'));
    await tester.scrollUntilVisible(nearbyButton, 300);
    await tester.ensureVisible(nearbyButton);
    await tester.pump();
    await tester.tap(nearbyButton);
    await tester.pumpAndSettle();

    expect(find.byType(JapaneseSocialHub), findsOneWidget);
    expect(find.text('Tìm học viên MINAMI quanh bạn'), findsOneWidget);
    expect(find.text('Đăng nhập để tìm quanh đây'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Facebook webview: Google is primary CTA, Email secondary, at 320px',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: MinamiHomeShell(socialInAppBrowser: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('home-google-login-button')), findsOneWidget);
    expect(find.text('Đăng nhập Google — không cần tạo tài khoản'), findsWidgets);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Đăng nhập Facebook (sắp mở)'), findsOneWidget);
    expect(find.textContaining('không cần qua trình duyệt ngoài'),
        findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('home-email-login-button')));
    await tester.pumpAndSettle();

    // Hộp thoại: Google nổi nhất ở trên, Email là lựa chọn phụ bên dưới.
    expect(find.byKey(const Key('auth-google-button')), findsOneWidget);
    expect(find.text('Đăng nhập Google — không cần tạo tài khoản'), findsWidgets);
    expect(find.textContaining('hoặc dùng Email'), findsOneWidget);
    expect(find.byKey(const Key('auth-email-field')), findsOneWidget);
    expect(find.byKey(const Key('auth-password-field')), findsOneWidget);
    expect(find.text('Đăng nhập bằng Email'), findsOneWidget);
    final googleTop = tester.getTopLeft(find.byKey(const Key('auth-google-button'))).dy;
    final emailTop = tester.getTopLeft(find.byKey(const Key('auth-email-field'))).dy;
    expect(googleTop, lessThan(emailTop));
    expect(find.text('Đăng nhập Facebook (sắp mở)'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Facebook webview dialog fits 390px and toggles to sign-in',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SocialAuthDialog(
            startWithSignUp: true,
            socialInAppBrowser: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Đăng nhập Google — không cần tạo tài khoản'), findsOneWidget);
    expect(find.text('Tạo tài khoản bằng Email'), findsOneWidget);
    final toggle = find.byKey(const Key('auth-toggle-signup-button'));
    await tester.ensureVisible(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Đăng nhập bằng Email'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Cuộc sống tab (initialIndex 3) shows life page, not home',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: MinamiHomeShell(initialIndex: 3)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Sống tốt hơn tại Nhật'), findsOneWidget);
    expect(find.text('Học tiếng Nhật & tiếng Trung cho người Việt sống tại Nhật'),
        findsNothing);
    expect(tester.takeException(), isNull);
  });
}
