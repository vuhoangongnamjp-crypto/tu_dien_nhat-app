import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/game_sfx.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/kagoshima_roleplay_data.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/minami_rpg_multiplayer.dart';
import 'package:tu_dien_nhat/features/kagoshima_roleplay/roleplay_world.dart';
import 'package:tu_dien_nhat/screens/minami_kagoshima_roleplay_screen.dart';
import 'package:tu_dien_nhat/social/supabase_social_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    // Start Supabase outside widget-test fake async so GoTrue's auto-refresh
    // timer is not left pending when the Google-only login dialog is tested.
    await SupabaseSocialService.initialize();
  });

  test('remote RPG player payload preserves identity and scene position', () {
    final player = RpgRemotePlayer.fromPayload({
      'user_id': 'member-1',
      'display_name': 'Nam',
      'scene_id': 'street',
      'x': 120.5,
      'y': 88,
      'gender': 'male',
      'avatar_url': 'https://example.test/avatar.png',
      'voice_enabled': true,
    });
    expect(player.userId, 'member-1');
    expect(player.displayName, 'Nam');
    expect(player.sceneId, 'street');
    expect(player.x, 120.5);
    expect(player.y, 88);
    expect(player.gender, 'male');
    expect(player.avatarUrl, 'https://example.test/avatar.png');
    expect(player.voiceEnabled, isTrue);
  });

  group('Kagoshima roleplay data', () {
    test('eight locations and eight characters, each with a quest', () {
      expect(kagoshimaLocations, hasLength(8));
      expect(kagoshimaCharacters, hasLength(8));
      final ids = kagoshimaLocations.map((l) => l.id).toSet();
      expect(
        ids,
        containsAll(['postoffice', 'supermarket', 'vending', 'combini']),
      );
      final locationIds = kagoshimaLocations.map((l) => l.id).toSet();
      for (final character in kagoshimaCharacters) {
        expect(locationIds, contains(character.locationId));
        expect(character.steps, hasLength(3));
        expect(character.maxPoints, 30);
      }
    });

    test('Dazaifu tone shifts across campus, torii, bridge and hall', () {
      expect(dazaifuSceneTone('dazaifu-street', 200), 'campus');
      expect(dazaifuSceneTone('dz-classroom', 450), 'campus');
      expect(dazaifuSceneTone('dazaifu-street', 1800), 'torii');
      expect(dazaifuSceneTone('dz-tenmangu', 150), 'torii');
      expect(dazaifuSceneTone('dz-tenmangu', 600), 'bridge');
      expect(dazaifuSceneTone('dz-tenmangu', 1700), 'hall');
      expect(dazaifuSceneTone('street', 500), 'none');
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

    test('city list: Kagoshima + Dazaifu open, other lived cities locked', () {
      expect(roleplayCities.first.id, 'kagoshima');
      expect(roleplayCities.first.unlocked, isTrue);
      final unlocked = roleplayCities.where((c) => c.unlocked).map((c) => c.id);
      expect(unlocked, containsAll(['kagoshima', 'dazaifu']));
      final locked = roleplayCities.where((c) => !c.unlocked).map((c) => c.id);
      expect(locked, containsAll(['hakata', 'fukuyama', 'hiroshima']));
      expect(locked, isNot(contains('dazaifu')));
    });

    test('Dazaifu chapter: school + Tenmangu, 6 locations, 6 characters', () {
      expect(dazaifuLocations, hasLength(6));
      expect(dazaifuCharacters, hasLength(6));
      final ids = dazaifuLocations.map((l) => l.id).toSet();
      expect(ids, contains('dz-tenmangu'));
      for (final c in dazaifuCharacters) {
        expect(ids, contains(c.locationId));
        expect(c.steps.length, c.locationId == 'dz-tenmangu' ? 4 : 3);
        expect(c.maxPoints, c.steps.length * 10);
        for (final step in c.steps) {
          expect(
            step.choices.map((x) => x.points).toSet(),
            containsAll(<int>[10, 5, 0]),
          );
        }
      }
      // Tenmangu is mentioned in the sempai quest.
      final sempai = dazaifuCharacters.first;
      expect(sempai.steps.map((s) => s.npcJa).join(), contains('天満宮'));
      // Tenmangu miko quest covers prayer, omamori, umegae mochi, directions.
      final miko = dazaifuCharacters.last;
      expect(miko.locationId, 'dz-tenmangu');
      final allJa = miko.steps
          .expand((st) => [st.npcJa, ...st.choices.map((c) => c.ja)])
          .join();
      for (final word in ['お参り', '合格', 'お守り', '梅ヶ枝餅', '太宰府駅']) {
        expect(allJa, contains(word));
      }
      final match = matchSpokenInContext(
        ['合格のお守りを一つください'],
        miko.steps[1].choices,
        locationId: 'dz-tenmangu',
      );
      expect(match.index, 0);
      expect(match.inContext, isTrue);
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
      expect(matchSpokenAlternatives(['今日はいい天気', 'おにぎりどこ'], choices), 1);
    });

    test('negative phrase variants are understood', () {
      // Last step of elderly-local has いりません as wrong choice.
      final negChoices = kagoshimaCharacters
          .firstWhere((c) => c.id == 'elderly-local')
          .steps
          .last
          .choices;
      expect(matchSpokenReply('要りません', negChoices), 2);
      expect(matchSpokenReply('いりまん', negChoices), 2);
      expect(matchSpokenReply('イリマセン', negChoices), 2);
    });

    test('unrelated transcript is unclear, not wrong', () {
      final dzChoices = dazaifuCharacters[2].steps.first.choices;
      final match = matchSpokenInContext(
        ['今日はいい天気ですね', 'ラーメンが食べたい'],
        dzChoices,
        locationId: 'dz-classroom',
      );
      expect(match.index, -1);
      expect(match.isClear, isFalse);
      expect(match.confidence, lessThan(0.5));
    });

    test('context vocabulary prefers in-context alternative', () {
      final dzChoices = dazaifuCharacters[3].steps.first.choices;
      final match = matchSpokenInContext(
        ['お金がほしいです', 'すみません、奨学金の申し込みについて聞きたいんですが'],
        dzChoices,
        locationId: 'dz-office',
      );
      expect(match.index, 0);
      expect(match.inContext, isTrue);
      expect(match.confidence, greaterThan(0.8));
    });

    test('partial polite key phrase counts as progress', () {
      final dzChoices = dazaifuCharacters[4].steps.last.choices;
      final match = matchSpokenInContext(
        ['お願いします'],
        dzChoices,
        locationId: 'dz-library',
      );
      expect(match.isClear, isTrue);
      expect(match.partial, isTrue);
      expect(dzChoices[match.index].points, greaterThan(0));
    });

    test('noise, fillers and misheard polite phrases still match', () {
      expect(matchSpokenReply('えっと、すいません、おにぎりはどこですか', choices), 0);
      final dzChoices = dazaifuCharacters[4].steps.last.choices;
      final partial = matchSpokenInContext(
        ['おねがいしまん'],
        dzChoices,
        locationId: 'dz-library',
      );
      expect(partial.isClear, isTrue);
      expect(partial.partial, isTrue);
    });

    test('alternatives scoring prefers in-context interpretation', () {
      final office = dazaifuCharacters[3].steps.first.choices;
      final match = matchSpokenInContext(
        ['すみません', 'すみません、奨学金の申し込みについて聞きたいんですが'],
        office,
        locationId: 'dz-office',
      );
      expect(match.index, 0);
      expect(match.partial, isFalse);
      expect(match.inContext, isTrue);
      expect(match.heard, contains('奨学金'));
    });

    test('expanded scene vocabulary covers every location', () {
      for (final location in [...kagoshimaLocations, ...dazaifuLocations]) {
        final vocab = roleplayContextVocabulary[location.id];
        expect(vocab, isNotNull, reason: location.id);
        expect(vocab!.length, greaterThanOrEqualTo(10), reason: location.id);
      }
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

    Future<void> pumpGame(
      WidgetTester tester, {
      bool micEnabled = false,
      bool? facebookWebview,
    }) async {
      tester.view.physicalSize = const Size(390, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(
            micEnabled: micEnabled,
            facebookWebview: facebookWebview,
            testAuthenticated: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('requires a member session before entering the game', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(testUnauthenticated: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('MINAMI RPG dành cho thành viên'), findsOneWidget);
      expect(find.text('Đăng nhập / đăng ký bằng Google'), findsOneWidget);
      expect(find.textContaining('Lần đầu dùng Google'), findsOneWidget);
      expect(find.text('Tạo tài khoản thành viên'), findsNothing);
      expect(find.byKey(const Key('game-minimap')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('game login opens Google-only Supabase OAuth dialog', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(testUnauthenticated: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng nhập / đăng ký bằng Google'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng nhập MINAMI RPG'), findsOneWidget);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);
      expect(find.text('Đăng nhập Email'), findsNothing);
      expect(find.text('Đăng nhập Facebook'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offers male/female presets and keeps photo upload optional', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(testCharacterSetup: true),
        ),
      );
      await tester.pump();
      expect(find.text('Tạo nhân vật MINAMI RPG'), findsOneWidget);
      expect(find.byKey(const Key('rpg-character-male')), findsOneWidget);
      expect(find.byKey(const Key('rpg-character-female')), findsOneWidget);
      expect(find.text('Ảnh đại diện (không bắt buộc)'), findsOneWidget);
      expect(find.text('Chọn ảnh từ thiết bị'), findsOneWidget);
      await tester.tap(find.byKey(const Key('rpg-character-female')));
      await tester.pump();
      expect(tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Vào thế giới 3D'),
      ).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders street, cities and quests at 390px', (tester) async {
      await pumpGame(tester);
      expect(find.text('Phố Nhật nhập vai MINAMI'), findsWidgets);
      expect(find.textContaining('Kagoshima 鹿児島'), findsOneWidget);
      // City selector is one compact horizontal row, not a vertical stack.
      final kagoshimaChip = tester.getTopLeft(
        find.byKey(const Key('city-kagoshima')),
      );
      final dazaifuChip = tester.getTopLeft(
        find.byKey(const Key('city-dazaifu')),
      );
      expect(dazaifuChip.dy, kagoshimaChip.dy);
      expect(dazaifuChip.dx, greaterThan(kagoshimaChip.dx));
      expect(find.textContaining('NHIỆM VỤ TRÊN PHỐ'), findsOneWidget);
      // Third-person HUD: minimap top-left, joystick bottom-left.
      expect(find.byKey(const Key('game-minimap')), findsOneWidget);
      expect(find.byKey(const Key('kagoshima-joystick')), findsOneWidget);
      final minimap = tester.getTopLeft(find.byKey(const Key('game-minimap')));
      final joystick = tester.getTopLeft(
        find.byKey(const Key('kagoshima-joystick')),
      );
      expect(minimap.dy, lessThan(joystick.dy));
      expect(minimap.dx, lessThan(60));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap quest, choose polite reply, score and feedback', (
      tester,
    ) async {
      await pumpGame(tester);
      await tester.ensureVisible(
        find.textContaining('Yuki · Nhân viên combini'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('いらっしゃいませ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('いらっしゃいませ'), findsOneWidget);

      // Slim audio bar shifted the chip under the app bar; align it
      // lower in the viewport so it stays fully tappable.
      await Scrollable.ensureVisible(
        tester.element(find.textContaining('すみません、おにぎりはどこですか？')),
        alignment: 0.35,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('すみません、おにぎりはどこですか？'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rất lịch sự'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mic unavailable shows Vietnamese guidance, choices remain', (
      tester,
    ) async {
      await pumpGame(tester, micEnabled: false);
      await tester.ensureVisible(
        find.textContaining('Tanaka · Chủ quán ramen'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Tanaka · Chủ quán ramen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.text('Bật mic nói tiếng Nhật (giữ để nói)'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bật mic nói tiếng Nhật (giữ để nói)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Safari/Chrome'), findsOneWidget);
      expect(find.textContaining('Chip gợi ý'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('combini sign is MINAMI マート, not コンビニ twice', () {
      final combini = kagoshimaLocations.firstWhere((l) => l.id == 'combini');
      expect(combini.sign, 'MINAMI マート');
      expect(combini.nameJa, 'コンビニ');
    });

    test('synthesized SFX recipes: door two-tone, beep, ting', () {
      final door = sfxNotes(GameSfx.doorChime);
      expect(door, hasLength(2));
      expect(door.first.freq, greaterThan(door.last.freq));
      expect(sfxNotes(GameSfx.barcodeBeep).first.freq, greaterThan(1500));
      expect(sfxNotes(GameSfx.scoreTing), hasLength(3));
      for (final sfx in GameSfx.values) {
        for (final note in sfxNotes(sfx)) {
          expect(note.gain, lessThan(0.25));
          expect(note.dur, greaterThan(0));
        }
      }
    });

    testWidgets('dialogue shows avatar expression and vocab chips', (
      tester,
    ) async {
      await pumpGame(tester);
      await tester.ensureVisible(
        find.textContaining('Yuki · Nhân viên combini'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('npc-avatar')), findsOneWidget);
      await tester.ensureVisible(find.textContaining('Từ vựng nhanh'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Từ vựng nhanh'), findsOneWidget);
      expect(find.byType(ActionChip), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    test('mic sample sentences cover torii, bridge, hall, university', () {
      expect(micSampleSentences.keys,
          containsAll(['torii', 'bridge', 'hall', 'university']));
      for (final samples in micSampleSentences.values) {
        expect(samples, hasLength(2));
        for (final sample in samples) {
          expect(sample.ja, isNotEmpty);
          expect(sample.romaji, isNotEmpty);
          expect(sample.vi, isNotEmpty);
        }
      }
      expect(micSamplesForLocation('dz-tenmangu'), hasLength(6));
      expect(micSamplesForLocation('dz-classroom'), hasLength(2));
      // Context vocab recognises the sample phrases in-scene.
      expect(roleplayContextVocabulary['dz-tenmangu'],
          containsAll(['鳥居をくぐります', '赤い橋', '学業成就']));
      expect(roleplayContextVocabulary['dz-classroom'],
          containsAll(['日本経済大学', '授業は何時から']));
    });

    test('Dazaifu route: 4 scenes, chips, no scoring, audioKeys', () {
      expect(dazaifuRoute.map((e) => e.id),
          ['torii', 'bridge', 'hall', 'university']);
      for (final scene in dazaifuRoute) {
        expect(scene.scoring, isFalse);
        expect(scene.introJp, isNotEmpty);
        expect(scene.keywords, hasLength(2));
        expect(scene.chips.map((c) => c.type), ['polite', 'short', 'ask_back']);
        for (final chip in scene.chips) {
          expect(chip.expression, isNotEmpty);
          expect(chip.sfx, 'soft_chime');
          expect(dazaifuAudioKeyText(chip.audioKey), chip.jp);
        }
      }
      final toriiPolite = dazaifuRoute.first.chips.first;
      expect(toriiPolite.replyJp, 'ええ、ここから境内に入りますよ。');
      expect(toriiPolite.expression, 'smile_nod');
    });

    testWidgets('hint shows suggested answer for beginners', (tester) async {
      await pumpGame(tester);
      await tester.ensureVisible(
        find.textContaining('Yuki · Nhân viên combini'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Yuki · Nhân viên combini'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gợi ý câu trả lời'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Gợi ý: bạn có thể nói câu này'),
        findsOneWidget,
      );
      expect(find.textContaining('không trừ điểm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Facebook webview shows mic banner and copy link button', (
      tester,
    ) async {
      await pumpGame(tester, facebookWebview: true);
      expect(find.byKey(const Key('facebook-mic-banner')), findsOneWidget);
      expect(
        find.textContaining('Mic không dùng được trong Facebook'),
        findsOneWidget,
      );
      expect(find.textContaining('Mở bằng Safari/Chrome'), findsOneWidget);
      expect(find.byKey(const Key('copy-game-link')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'acceptance: version, player label, audio bar and chips visible',
        (tester) async {
      await pumpGame(tester);
      expect(find.text('2.5D v2027.01.02.1 · Dazaifu 3D'), findsOneWidget);
      expect(find.byKey(const Key('person-label-Thành viên kiểm thử')), findsOneWidget);
      await tester.tap(find.byKey(const Key('city-dazaifu')));
      await tester.pumpAndSettle();
      expect(find.text('2.5D v2027.01.02.1 · Dazaifu 3D'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('Mei · Miko'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Mei · Miko'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('game-audio-bar')), findsOneWidget);
      expect(find.text('Nghe lại'), findsOneWidget);
      expect(find.text('Tắt tiếng'), findsOneWidget);
      expect(find.textContaining('TTS ·'), findsOneWidget);
      expect(find.byKey(const Key('npc-avatar')), findsOneWidget);
      final chips = find.textContaining('Chip gợi ý');
      final mic = find.text('Bật mic nói tiếng Nhật (giữ để nói)');
      expect(chips, findsOneWidget);
      expect(mic, findsOneWidget);
      expect(tester.getTopLeft(chips).dy, lessThan(tester.getTopLeft(mic).dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('switch to Dazaifu shows school quests and photo credit', (
      tester,
    ) async {
      await pumpGame(tester);
      await tester.tap(find.byKey(const Key('city-dazaifu')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đường hoa anh đào Dazaifu'), findsWidgets);
      expect(find.textContaining('Ảnh Dazaifu'), findsWidgets);
      await tester.ensureVisible(find.textContaining('Chị Linh'));
      await tester.pumpAndSettle();
      expect(find.textContaining('NHIỆM VỤ Ở DAZAIFU'), findsOneWidget);
      expect(find.textContaining('Thầy Mori'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('landscape layout', () {
    testWidgets('wide scene renders in landscape', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: MinamiKagoshimaRoleplayScreen(
            micEnabled: false,
            facebookWebview: false,
            testAuthenticated: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('game-minimap')), findsOneWidget);
      final scene = tester.getSize(
        find.byKey(const Key('kagoshima-game-viewport')),
      );
      expect(scene.width, greaterThan(scene.height));
      expect(tester.takeException(), isNull);
    });
  });

  group('walkable world', () {
    WorldEngine engine() => WorldEngine(
          scenes: {
            'street': buildStreetScene(),
            for (final l in kagoshimaLocations)
              l.id: buildInteriorScene(l.id, l.nameVi),
          },
        );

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
      for (var i = 0; i < 30; i++) {
        e.update(1 / 60, const Vec(-1, 0));
      }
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

    test('Dazaifu sakura road: walk in classroom door and back out', () {
      final e = WorldEngine(
        scenes: {
          'street': buildStreetScene(),
          'dazaifu-street': buildDazaifuStreetScene(),
          for (final l in dazaifuLocations)
            l.id: buildInteriorScene(
              l.id,
              l.nameVi,
              returnSceneId: 'dazaifu-street',
              returnSpawn: dazaifuDoorSpawn(l.id),
            ),
        },
      );
      e.teleport('dazaifu-street', dazaifuDoorSpawn('dz-classroom'));
      Door? door;
      for (var i = 0; i < 60 && door == null; i++) {
        door = e.update(1 / 60, const Vec(0, -1));
      }
      expect(e.player.sceneId, 'dz-classroom');
      expect(e.scene.isInterior, isTrue);
      e.teleport('dz-classroom', const Vec(450, 500));
      door = null;
      for (var i = 0; i < 120 && door == null; i++) {
        door = e.update(1 / 60, const Vec(0, 1));
      }
      expect(e.player.sceneId, 'dazaifu-street');
      for (final l in dazaifuLocations) {
        final scene = buildInteriorScene(
          l.id,
          l.nameVi,
          returnSceneId: 'dazaifu-street',
          returnSpawn: dazaifuDoorSpawn(l.id),
        );
        expect(scene.npcs, hasLength(1));
        expect(scene.doors.single.toSceneId, 'dazaifu-street');
      }
      // Tenmangu at the end of the sakura road: walk in, meet the miko.
      e.teleport('dazaifu-street', dazaifuDoorSpawn('dz-tenmangu'));
      door = null;
      for (var i = 0; i < 60 && door == null; i++) {
        door = e.update(1 / 60, const Vec(0, -1));
      }
      expect(e.player.sceneId, 'dz-tenmangu');
      e.teleport('dz-tenmangu', const Vec(1620, 470));
      expect(e.nearbyNpc(), isNotNull);
    });

    test('Tenmangu photo approach: torii to hall zones, Mei at hall', () {
      expect(tenmanguZones.map((z) => z.id), [
        'torii',
        'bridge',
        'pond',
        'approach',
        'hall',
        'temizuya',
      ]);
      final scene = buildInteriorScene(
        'dz-tenmangu',
        'Đền Dazaifu Tenmangu',
        returnSceneId: 'dazaifu-street',
        returnSpawn: dazaifuDoorSpawn('dz-tenmangu'),
      );
      expect(scene.width, tenmanguSceneWidth);
      expect(scene.npcs.single.position.x, 1620);
      expect(scene.doors.single.zone.left, lessThan(100));
      // Walkable path band stays clear of obstacles.
      for (final o in scene.obstacles) {
        expect(o.bottom, lessThanOrEqualTo(430));
      }
    });

    test('third-person camera anchors player lower-centre', () {
      final cam = thirdPersonCameraOffset(
        player: const Vec(840, 500),
        sceneWidth: 1680,
        sceneHeight: 760,
        viewWidth: 600,
        viewHeight: 450,
      );
      // Player sits at 68% down the view, not centred.
      expect((500 - cam.y) / 450, closeTo(0.68, 0.01));
      expect((840 - cam.x) / 600, closeTo(0.5, 0.01));
    });

    test('depth scale grows toward camera; minimap projection clamps', () {
      expect(depthScale(700, 760), greaterThan(depthScale(100, 760)));
      expect(depthScale(0, 760), closeTo(0.72, 0.01));
      final m = minimapPoint(const Vec(9999, -5), 1680, 760, 100, 80);
      expect(m.x, 100);
      expect(m.y, 0);
    });

    test('nearby door detected for action hint', () {
      final e = engine();
      e.teleport('street', streetDoorSpawn('combini'));
      expect(e.nearbyDoor(), isNotNull);
      e.teleport('street', const Vec(840, 720));
      expect(e.nearbyDoor(), isNull);
    });

    test('ambient street life moves: pedestrians, cars, bicycle', () {
      final a = ambientActorsAt(0, 2620);
      final b = ambientActorsAt(5, 2620);
      expect(a.where((x) => x.kind == AmbientKind.pedestrian), hasLength(5));
      expect(a.where((x) => x.kind == AmbientKind.car), hasLength(2));
      expect(a.where((x) => x.kind == AmbientKind.bicycle), hasLength(1));
      for (var i = 0; i < a.length; i++) {
        expect(b[i].position.x, isNot(closeTo(a[i].position.x, 0.01)));
        expect(b[i].position.x, inInclusiveRange(0, 2620));
      }
    });

    test('ambient train, bus and birds keep the town alive', () {
      final a = ambientActorsAt(2, 2620);
      expect(a.where((x) => x.kind == AmbientKind.train), hasLength(1));
      expect(a.where((x) => x.kind == AmbientKind.bus), hasLength(1));
      expect(a.where((x) => x.kind == AmbientKind.bird), hasLength(3));
      final b = ambientActorsAt(7, 2620);
      for (final kind in [AmbientKind.train, AmbientKind.bus]) {
        expect(
          b.firstWhere((x) => x.kind == kind).position.x,
          isNot(closeTo(a.firstWhere((x) => x.kind == kind).position.x, 0.01)),
        );
      }
    });

    test('NPC gestures: wave near player, bow talking, stroll/idle free', () {
      final wave = npcAnimationAt(1, playerNear: true);
      expect(wave.gesture, NpcGesture.wave);
      expect(wave.armRaise, greaterThan(0.4));
      final bow = npcAnimationAt(0.4, talking: true);
      expect(bow.gesture, NpcGesture.bow);
      expect(bow.bowDepth, greaterThan(0.2));
      final stroll = npcAnimationAt(2);
      expect(stroll.gesture, NpcGesture.stroll);
      expect(stroll.offsetX.abs(), greaterThan(1));
      final idle = npcAnimationAt(9);
      expect(idle.gesture, NpcGesture.idle);
      expect(idle.headTurn.abs(), lessThanOrEqualTo(0.8));
    });

    test('head turn and sun shadow follow direction and depth', () {
      expect(headTurnToward(const Vec(100, 100), const Vec(400, 100)), 1);
      expect(headTurnToward(const Vec(400, 100), const Vec(100, 100)), -1);
      expect(headTurnToward(const Vec(100, 100), const Vec(103, 100)), 0);
      final near = sunShadow(700, 760);
      final far = sunShadow(100, 760);
      expect(near.length, greaterThan(far.length));
      expect(near.offsetX, greaterThan(0));
      expect(near.alpha, inInclusiveRange(0.1, 0.5));
    });

    test('movement eases in and out instead of snapping', () {
      final e = engine();
      e.teleport('street', const Vec(1000, 620));
      e.update(1 / 60, const Vec(1, 0));
      final early = e.player.velocity.length;
      expect(early, greaterThan(0));
      expect(early, lessThan(PlayerState.speed));
      for (var i = 0; i < 40; i++) {
        e.update(1 / 60, const Vec(1, 0));
      }
      expect(e.player.velocity.length, closeTo(PlayerState.speed, 5));
      for (var i = 0; i < 40; i++) {
        e.update(1 / 60, const Vec(0, 0));
      }
      expect(e.player.moving, isFalse);
    });

    test('new locations teach real vocab in context', () {
      final post = kagoshimaCharacters.firstWhere(
        (c) => c.locationId == 'postoffice',
      );
      final match = matchSpokenInContext(
        ['この荷物をベトナムへ送りたいです'],
        post.steps.first.choices,
        locationId: 'postoffice',
      );
      expect(match.index, 0);
      expect(match.inContext, isTrue);
      final market = kagoshimaCharacters.firstWhere(
        (c) => c.locationId == 'supermarket',
      );
      expect(
        market.steps.expand((s) => s.choices.map((c) => c.ja)).join(),
        contains('賞味期限'),
      );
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
