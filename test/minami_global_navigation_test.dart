import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/main.dart';
import 'package:tu_dien_nhat/screens/minami_section_navigation.dart';

void main() {
  testWidgets(
    'global section navigation stays available above pushed feature routes',
    (tester) async {
      await tester.pumpWidget(
        const JapaneseDictionaryApp(enableSocialAutoInit: false),
      );
      await tester.pump();

      expect(find.byType(MinamiSectionNavigation), findsOneWidget);

      minamiNavigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Feature deep link detail')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Feature deep link detail'), findsOneWidget);
      expect(find.byType(MinamiSectionNavigation), findsOneWidget);

      final navigationBar = find.byType(NavigationBar);
      expect(navigationBar, findsOneWidget);
      final navigationRect = tester.getRect(navigationBar);
      await tester.tapAt(
        Offset(navigationRect.left + navigationRect.width * 0.7,
            navigationRect.center.dy),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sống tốt hơn tại Nhật'), findsOneWidget);
      expect(find.byType(MinamiSectionNavigation), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SNS deep link starts with the matching section selected',
      (tester) async {
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/chinese-lessons'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/dictionary-ja?q=食べる'),
      ),
      2,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/driving-license'),
      ),
      3,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/social'),
      ),
      4,
    );
  });
}
