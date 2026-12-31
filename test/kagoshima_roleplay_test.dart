import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/kagoshima_roleplay_data.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/roleplay_world.dart';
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
      expect(
          locked, containsAll(['dazaifu', 'hakata', 'fukuyama', 'hiroshima']));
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

    test('tolerant to mishearings, kana and variants', () {
      // Katakana + dropped particle
      expect(matchSpokenReply('スミマセン オニギリ ドコデスカ', choices), 0);
      // One sound misheard
      expect(matchSpokenReply('すみません、おにぎりはどこですた', choices), 0);
      // Alternatives: first wrong, second matches
      expect(
        matchSpokenAlternatives(['今日はいい天気', 'おにぎりどこ'], choices),
        1,
      );
    });

    test('negative phrase variants are understood', () {
      // Last step of elderly-local has いりません as wrong choice.
      final negChoices = kagoshimaCharacters.last.steps.last.choices;
      expect(matchSpokenReply('要りません', negChoices), 2);
      expect(matchSpokenReply('いりまん', negChoices), 2);
      expect(matchSpokenReply('イリマセン', negChoices), 2);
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

    Future<void> pumpGame(WidgetTester tester,
        {bool micEnabled = false}) async {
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
      await tester
          .ensureVisible(find.textContaining('Yuki · Nhân viên combini'));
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
      await tester
          .ensureVisible(find.textContaining('Tanaka · Chủ quán ramen'));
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
      await tester
          .ensureVisible(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('Gợi ý: bạn có thể nói câu này'), findsOneWidget);
      expect(find.textContaining('giảm nhẹ điểm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('walkable world', () {
    WorldEngine engine() => WorldEngine(scenes: {
          'street': buildStreetScene(),
          for (final l in kagoshimaLocations)
            l.id: buildInteriorScene(l.id, l.nameVi),
        });

    test('player walks smoothly and facing flips', () {
      final e = engine();
      final start = e.player.position;
      for (var i = 0; i < 30; i++) {
        e.update(1 / 60, const Vec(1, 0));
      }
      expect(e.player.position.x, greaterThan(start.x + 80));
      expect(e.player.facing, 1);
      expect(e.player.moving, isTrue);
      expect(e.player.walkPhase, greaterThan(0));
      e.update(1 / 60, const Vec(-1, 0));
      expect(e.player.facing, -1);
    });

    test('buildings block movement (collision)', () {
      final e = engine();
      final b = streetBuildings['combini']!;
      e.teleport('street', Vec(b.left - 30, b.center.y));
      for (var i = 0; i < 60; i++) {
        e.update(1 / 60, const Vec(1, 0));
      }
      expect(e.player.position.x, lessThan(b.left));
    });

    test('walk through combini door, inside, approach Yuki, exit', () {
      final e = engine();
      e.teleport('street', streetDoorSpawn('combini'));
      Door? door;
      for (var i = 0; i < 60 && door == null; i++) {
        door = e.update(1 / 60, const Vec(0, -1));
      }
      expect(door, isNotNull);
      expect(e.player.sceneId, 'combini');
      expect(e.scene.isInterior, isTrue);
      // Walk inside toward the counter where Yuki stands.
      e.teleport('combini', const Vec(670, 340));
      for (var i = 0; i < 120; i++) {
        e.update(1 / 60, const Vec(0, -1));
      }
      expect(e.nearbyNpc(), isNotNull);
      // Walk back down out the exit.
      e.teleport('combini', const Vec(450, 500));
      door = null;
      for (var i = 0; i < 120 && door == null; i++) {
        door = e.update(1 / 60, const Vec(0, 1));
      }
      expect(e.player.sceneId, 'street');
    });

    test('every building has an enterable interior with an NPC', () {
      for (final l in kagoshimaLocations) {
        final scene = buildInteriorScene(l.id, l.nameVi);
        expect(scene.npcs, hasLength(1));
        expect(scene.doors.single.toSceneId, 'street');
        expect(scene.obstacles, isNotEmpty);
      }
    });

    test('camera clamps to scene bounds', () {
      final cam = cameraOffset(
        player: const Vec(10, 10),
        sceneWidth: 1680,
        sceneHeight: 760,
        viewWidth: 600,
        viewHeight: 450,
      );
      expect(cam.x, 0);
      expect(cam.y, 0);
    });
  });
}
