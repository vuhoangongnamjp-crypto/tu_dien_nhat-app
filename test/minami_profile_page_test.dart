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
}
