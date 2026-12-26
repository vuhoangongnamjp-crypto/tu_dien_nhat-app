import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('BJT curriculum has complete unique vocabulary and three skill areas', () async {
    final raw = await rootBundle.loadString('assets/bjt/business_japanese_lessons.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final lessons = data['lessons'] as List<dynamic>;

    expect(lessons.length, 12);
    for (final rawLesson in lessons) {
      final lesson = rawLesson as Map<String, dynamic>;
      final id = lesson['id'] as String;
      final vocabulary = lesson['vocabulary'] as List<dynamic>;
      final words = vocabulary.map((item) => (item as Map<String, dynamic>)['word']).toSet();
      expect(vocabulary.length, 20, reason: '$id must have 20 vocabulary entries');
      expect(words.length, 20, reason: '$id must not repeat vocabulary');
      expect(lesson['grammar'], hasLength(3), reason: '$id must have 3 grammar notes');
      expect(lesson['dialogue'], hasLength(4), reason: '$id must have a four-line dialogue');
      expect(lesson['reading'], isNotEmpty, reason: '$id must have a Japanese reading passage');
      expect(lesson['readingVi'], isNotEmpty, reason: '$id must have a Vietnamese translation');
      final questions = lesson['questions'] as List<dynamic>;
      expect(questions, hasLength(3), reason: '$id must cover all three BJT sections');
      expect(questions.map((q) => (q as Map<String, dynamic>)['section']).toSet(), containsAll(['聴解', '聴読解', '読解']));
      for (final rawQuestion in questions) {
        final question = rawQuestion as Map<String, dynamic>;
        final options = question['options'] as List<dynamic>;
        expect(options, hasLength(4), reason: '$id question must have four options');
        expect(question['answer'], inInclusiveRange(0, 3));
        expect(question['explanation'], isNotEmpty);
      }
    }
  });
}
