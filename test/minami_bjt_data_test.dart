import 'dart:convert';
import 'dart:io';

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

  test('BJT draft examples have bilingual text, item source, and review-safe metadata', () {
    final file = File('docs/bjt_source_backed_examples_draft.json');
    expect(file.existsSync(), isTrue);
    final draft = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(draft['status'], <String, dynamic>{'verified': false, 'needs_review': true});
    final lessons = draft['lessons'] as List<dynamic>;
    expect(lessons, hasLength(12));
    final ids = <String>{};
    var exampleCount = 0;
    for (final rawLesson in lessons) {
      final lesson = rawLesson as Map<String, dynamic>;
      final id = lesson['lesson_id'] as String;
      expect(ids.add(id), isTrue, reason: 'Duplicate lesson ID: $id');
      expect(lesson['grammar_source_backed'], isEmpty,
          reason: 'Do not add grammar without direct evidence');
      expect(lesson['grammar_pending_count'], 3);
      final examples = lesson['vocabulary'] as List<dynamic>;
      for (final rawExample in examples) {
        final example = rawExample as Map<String, dynamic>;
        exampleCount++;
        expect(example['word'], isNotEmpty);
        expect(example['example_ja'], isNotEmpty);
        expect(example['example_vi'], isNotEmpty);
        expect(example['translation_status'], 'draft_translation');
        expect(example['verified'], false);
        expect(example['needs_review'], true);
        final source = example['source'] as Map<String, dynamic>;
        expect(source['url'], startsWith('https://'));
        expect(source['title'], isNotEmpty);
        expect(source['location'], isNotEmpty);
      }
    }
    expect(exampleCount, 11);
    final totals = draft['totals'] as Map<String, dynamic>;
    expect(totals['grammarItemsStillWithoutDirectEvidence'], 36);
  });

  test('BJT practice bank preserves IDs, answer references, and honest skill coverage', () async {
    final raw = await rootBundle.loadString('assets/bjt_practice.json');
    final items = jsonDecode(raw) as List<dynamic>;
    final ids = <int>{};
    final skills = <String, int>{'聴解': 0, '聴読解': 0, '読解': 0};
    var referenceOnly = 0;
    for (final rawItem in items) {
      final item = rawItem as Map<String, dynamic>;
      final id = item['id'] as int;
      expect(ids.add(id), isTrue, reason: 'Duplicate BJT practice ID: $id');
      expect(item['verified'], false);
      expect(item['needs_review'], true);
      expect(item['source_url'], startsWith('https://'));
      final questions = item['questions'] as List<dynamic>;
      if (questions.isEmpty) {
        referenceOnly++;
        expect(id, 4, reason: 'Only the documented structure reference may be empty');
        continue;
      }
      expect(questions, hasLength(1));
      final section = item['section'] as String;
      if (section.contains('聴解') && !section.contains('聴読解')) {
        skills['聴解'] = skills['聴解']! + questions.length;
      } else if (section.contains('聴読解')) {
        skills['聴読解'] = skills['聴読解']! + questions.length;
      } else if (section.startsWith('読解部門')) {
        skills['読解'] = skills['読解']! + questions.length;
      } else {
        fail('Unknown BJT skill category for ID $id: $section');
      }
      final answerKey = item['answer_key'] as List<dynamic>;
      expect(answerKey, hasLength(questions.length));
      for (var i = 0; i < questions.length; i++) {
        final question = questions[i] as Map<String, dynamic>;
        final options = question['options'] as List<dynamic>;
        expect(options, hasLength(4));
        final optionIndexes = options
            .map((option) => (option as Map<String, dynamic>)['index'] as int)
            .toSet();
        expect(optionIndexes.length, 4);
        expect(optionIndexes, contains(answerKey[i]));
        expect(question['question'], isNotEmpty);
        expect(question['explanation_vi'], isNotEmpty);
      }
    }
    expect(ids, hasLength(31));
    expect(referenceOnly, 1);
    expect(skills, <String, int>{'聴解': 0, '聴読解': 0, '読解': 30});
  });

  test('BJT curriculum optional source metadata never implies verified without review', () async {
    final raw = await rootBundle.loadString('assets/bjt/business_japanese_lessons.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final lessons = data['lessons'] as List<dynamic>;
    final lessonIds = <String>{};
    for (final rawLesson in lessons) {
      final lesson = rawLesson as Map<String, dynamic>;
      final id = lesson['id'] as String;
      expect(lessonIds.add(id), isTrue, reason: 'Duplicate lesson ID: $id');
      expect(lesson['verified'], false);
      expect(lesson['needs_review'], true);
      final vocabulary = lesson['vocabulary'] as List<dynamic>;
      final words = vocabulary
          .map((item) => (item as Map<String, dynamic>)['word'])
          .toSet();
      expect(words.length, vocabulary.length, reason: '$id has duplicate vocabulary');
      for (final rawWord in vocabulary) {
        final word = rawWord as Map<String, dynamic>;
        if (word.containsKey('example_ja')) {
          expect(word['example_ja'], isNotEmpty);
          expect(word['example_vi'], isNotEmpty);
          expect(word['source_url'], startsWith('https://'));
          expect(word['verified'], false);
          expect(word['needs_review'], true);
        }
      }
      for (final rawGrammar in lesson['grammar'] as List<dynamic>) {
        if (rawGrammar is Map<String, dynamic>) {
          expect(rawGrammar['example_ja'], isNotEmpty);
          expect(rawGrammar['example_vi'], isNotEmpty);
          expect(rawGrammar['source_url'], startsWith('https://'));
          expect(rawGrammar['verified'], false);
          expect(rawGrammar['needs_review'], true);
        }
      }
    }
  });

}
