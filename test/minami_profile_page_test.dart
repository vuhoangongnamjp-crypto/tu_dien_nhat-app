import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/social/minami_profile_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile back navigation is separate from explicit logout', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiProfilePage()));
    await tester.pump();

    expect(find.text('Trang cá nhân'), findsOneWidget);
    expect(find.byTooltip('Đăng xuất'), findsNothing);

    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng xuất khỏi MINAMI?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();

    expect(find.text('Đăng xuất khỏi MINAMI?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
