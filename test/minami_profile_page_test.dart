import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/social/minami_profile_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile back returns home without invoking logout', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MinamiProfilePage()),
              ),
              child: const Text('Mở hồ sơ'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Mở hồ sơ'));
    await tester.pumpAndSettle();
    expect(find.text('Trang cá nhân'), findsOneWidget);
    await tester.tap(find.byTooltip('Về trang chủ'));
    await tester.pumpAndSettle();
    expect(find.text('Mở hồ sơ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explicit logout requires confirmation', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiProfilePage()));
    await tester.pump();

    expect(find.text('Trang cá nhân'), findsOneWidget);
    expect(find.byTooltip('Đăng xuất'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Đăng xuất'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng xuất khỏi MINAMI?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng xuất khỏi MINAMI?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('profile deep link parsing and share url carry UTM', () {
    expect(
      minamiProfileIdFromUri(Uri.parse(
        'https://tudien.nhatnguminami.online/profile/abc-123?utm_source=facebook',
      )),
      'abc-123',
    );
    expect(minamiProfileIdFromUri(Uri.parse('/profile')), isNull);
    expect(minamiProfileIdFromUri(Uri.parse('/dictionary-ja')), isNull);
    final url = minamiProfileShareUrl('abc-123');
    expect(url, contains('/profile/abc-123'));
    expect(url, contains('utm_source=facebook'));
    expect(url, contains('utm_medium=share'));
  });

  testWidgets('public profile fits a small phone without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MinamiProfilePage(userId: 'abc-123')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Trang cá nhân'), findsOneWidget);
    expect(find.text('Kết bạn'), findsOneWidget);
    expect(find.text('Nhắn tin'), findsOneWidget);
    expect(find.byTooltip('Chia sẻ trang cá nhân'), findsOneWidget);
    expect(find.text('Bạn đang nghĩ gì?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
