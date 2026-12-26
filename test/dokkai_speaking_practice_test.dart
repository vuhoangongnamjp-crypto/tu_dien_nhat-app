import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/models/dokkai_clean_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('parses optional N3 speaking practice without changing legacy records', () {
    final legacy = DokkaiCleanItem.fromJson({
      'id': 1,
      'level': 'N3',
      'title': 'Legacy reading',
      'passage_jp': '本文です。',
      'translation_vi': 'Bài đọc cũ.',
      'questions': [],
      'answer_key': [],
      'notes_vi': '',
    });
    expect(legacy.speakingPractice, isNull);

    final withPractice = DokkaiCleanItem.fromJson({
      'id': 2,
      'level': 'N3',
      'title': 'Library',
      'passage_jp': '図書館です。',
      'translation_vi': 'Thư viện.',
      'questions': [],
      'answer_key': [],
      'notes_vi': '',
      'speaking_practice': {
        'scenario_vi': 'Hỏi cách mượn sách.',
        'dialogue_jp': '本を借りられますか。',
        'dialogue_vi': 'Tôi có thể mượn sách không?',
        'challenge_vi': 'Tự đóng vai người mượn sách.',
        'key_phrases': [
          {
            'japanese': '本を借りられますか',
            'reading': 'ほんをかりられますか',
            'meaning_vi': 'Tôi có thể mượn sách không?',
          }
        ],
      },
    });
    expect(withPractice.speakingPractice, isNotNull);
    expect(withPractice.speakingPractice!.scenarioVi, 'Hỏi cách mượn sách.');
    expect(withPractice.speakingPractice!.keyPhrases.single.reading,
        'ほんをかりられますか');
  });

  test('all existing N3 readings include practical roleplay data', () async {
    final source = await rootBundle.loadString('assets/n3_minami_original.json');
    final records = jsonDecode(source) as List<dynamic>;
    final items = records
        .whereType<Map>()
        .map((record) => DokkaiCleanItem.fromJson(
              Map<String, dynamic>.from(record),
            ))
        .toList();

    expect(items, hasLength(21));
    expect(items.every((item) => item.speakingPractice != null), isTrue);
    expect(
      items.every((item) =>
          item.speakingPractice!.dialogueJp.isNotEmpty &&
          item.speakingPractice!.keyPhrases.length >= 2 &&
          item.speakingPractice!.challengeVi.isNotEmpty),
      isTrue,
    );
  });
}
