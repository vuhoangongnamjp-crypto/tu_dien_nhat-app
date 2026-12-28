import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/main.dart';
import 'package:tu_dien_nhat/screens/minami_home_shell.dart';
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

      await tester.tap(find.byKey(const ValueKey('minami-nav-3')));
      await tester.pumpAndSettle();

      expect(find.byType(MinamiHomeShell), findsOneWidget);
      expect(
        tester.widget<MinamiHomeShell>(find.byType(MinamiHomeShell)).initialIndex,
        3,
      );
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Cuộc sống'),
        ),
        findsOneWidget,
      );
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
