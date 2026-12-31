import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/kagoshima_roleplay_data.dart';
import 'package:tu_dien_nhat/screens/minami_kagoshima_roleplay_screen.dart';

void main() {
  group('Kagoshima roleplay data', () {
    test('five locations and five characters, each with a quest', () {
      expect(kagoshimaLocations, hasLength(5));
      expect(kagoshimaCharacters, hasLength(5));
      final locationIds = kagoshimaLocations.map((l) => l.id).toSet();
      for (final character in kagoshimaCharacters) {
        expect(locationIds, contains(character.locationId));
        expect(character.steps, hasLength(3));
        expect(character.maxPoints, 30);
      }
    });

    test('every step has one polite, one casual and one wrong reply', () {
      for (final character in kagoshimaCharacters) {
        for (final step in character.steps) {
          expect(step.choices, hasLength(3));
          final points = step.choices.map((c) => c.points).toSet();
          expect(points, containsAll(<int>[10, 5, 0]));
          for (final choice in step.choices) {
            expect(choice.ja, isNotEmpty);
            expect(choice.reading, isNotEmpty);
            expect(choice.vi, isNotEmpty);
            expect(choice.feedbackVi, isNotEmpty);
            expect(choice.keywords, isNotEmpty);
          }
        }
      }
    });

    test('city list is extensible: Kagoshima open, lived cities locked', () {
      expect(roleplayCities.first.id, 'kagoshima');
      expect(roleplayCities.first.unlocked, isTrue);
      final locked = roleplayCities.where((c) => !c.unlocked).map((c) => c.id);
      expect(locked, containsAll(['dazaifu', 'hakata', 'fukuyama', 'hiroshima']));
    });
  });

  group('speech fuzzy matching', () {
    final choices = kagoshimaCharacters.first.steps.first.choices;

    test('matches polite spoken reply', () {
      expect(matchSpokenReply('すみません、おにぎりはどこですか', choices), 0);
    });

    test('matches casual spoken reply', () {
      expect(matchSpokenReply('おにぎりどこ', choices), 1);
    });

    test('no match for unrelated speech', () {
      expect(matchSpokenReply('今日はいい天気ですね', choices), -1);
      expect(matchSpokenReply('', choices), -1);
    });

    test('star rating thresholds', () {
      expect(questStars(30, 30), 3);
      expect(questStars(20, 30), 2);
      expect(questStars(5, 30), 1);
      expect(questStars(0, 30), 0);
    });
  });

  group('Kagoshima roleplay screen', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Future<void> pumpGame(WidgetTester tester, {bool micEnabled = false}) async {
      tester.view.physicalSize = const Size(390, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(micEnabled: micEnabled),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders street, cities and quests at 390px', (tester) async {
      await pumpGame(tester);
      expect(find.text('Phố Kagoshima nhập vai'), findsWidgets);
      expect(find.textContaining('Kagoshima 鹿児島'), findsOneWidget);
      expect(find.textContaining('Hakata · Sắp ra mắt'), findsOneWidget);
      expect(find.textContaining('NHIỆM VỤ TRÊN PHỐ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap quest, choose polite reply, score and feedback',
        (tester) async {
      await pumpGame(tester);
      await tester.ensureVisible(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('いらっしゃいませ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('いらっしゃいませ'), findsOneWidget);

      await tester.ensureVisible(find.text('すみません、おにぎりはどこですか？'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('すみません、おにぎりはどこですか？'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rất lịch sự'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mic unavailable shows Vietnamese guidance, choices remain',
        (tester) async {
      await pumpGame(tester, micEnabled: false);
      await tester.ensureVisible(find.textContaining('Tanaka · Chủ quán ramen'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Tanaka · Chủ quán ramen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Bật mic nói tiếng Nhật'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bật mic nói tiếng Nhật'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Safari/Chrome'), findsOneWidget);
      expect(find.textContaining('Hoặc chạm chọn câu trả lời'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hint shows suggested answer for beginners', (tester) async {
      await pumpGame(tester);
      await tester.ensureVisible(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gợi ý: bạn có thể nói câu này'), findsOneWidget);
      expect(find.textContaining('giảm nhẹ điểm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
