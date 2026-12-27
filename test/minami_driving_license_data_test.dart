import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('driving-license question bank has valid schema and traceable official sources', () async {
    final raw = await rootBundle.loadString(
      'assets/driving_license/sample_questions.json',
    );
    final data = jsonDecode(raw) as Map<String, dynamic>;

    expect(data['schema_version'], 1);
    expect(data['module'], 'minami_driving_license');
    expect(DateTime.tryParse(data['updated_at'] as String), isNotNull);

    final sources = data['sources'] as List<dynamic>;
    final sourceIds = <String>{};
    for (final rawSource in sources) {
      final source = rawSource as Map<String, dynamic>;
      expect(sourceIds.add(source['id'] as String), isTrue);
      final uri = Uri.parse(source['url'] as String);
      expect(uri.scheme, 'https');
      expect(uri.host, anyOf('www.npa.go.jp', 'www.mlit.go.jp'));
      expect(source['authority'], isNotEmpty);
      expect(source['title'], isNotEmpty);
      expect(DateTime.tryParse(source['accessed_at'] as String), isNotNull);
    }

    final questions = data['questions'] as List<dynamic>;
    expect(questions.length, greaterThanOrEqualTo(30));
    final questionIds = <String>{};
    final categoryCounts = <String, int>{};
    for (final rawQuestion in questions) {
      final question = rawQuestion as Map<String, dynamic>;
      expect(questionIds.add(question['id'] as String), isTrue);
      final category = question['category'] as String;
      expect(['karimen', 'honmen', 'gentsuki'], contains(category));
      categoryCounts.update(category, (count) => count + 1, ifAbsent: () => 1);
      expect(question['topic'], isNotEmpty);
      expect(question['question_ja'], isNotEmpty);
      expect(question['question_vi'], isNotEmpty);
      expect(question['explanation_vi'], isNotEmpty);
      expect(DateTime.tryParse(question['updated_at'] as String), isNotNull);
      final choices = question['choices'] as List<dynamic>;
      expect(choices.length, greaterThanOrEqualTo(2));
      final choiceIds = <String>{};
      for (final rawChoice in choices) {
        final choice = rawChoice as Map<String, dynamic>;
        expect(choiceIds.add(choice['id'] as String), isTrue);
        expect(choice['text_ja'], isNotEmpty);
        expect(choice['text_vi'], isNotEmpty);
      }
      expect(choiceIds, contains(question['correct_answer']));
      final refs = question['source_ids'] as List<dynamic>;
      expect(refs, isNotEmpty);
      for (final ref in refs) {
        expect(sourceIds, contains(ref));
      }
    }
    for (final category in ['karimen', 'honmen', 'gentsuki']) {
      expect(categoryCounts[category], greaterThanOrEqualTo(10));
    }

    // Guard against regressing to the obsolete 50cc-only description of 原付.
    final gentsukiQuestions = questions
        .map((q) => q as Map<String, dynamic>)
        .where((q) => q['category'] == 'gentsuki')
        .toList();
    expect(gentsukiQuestions.any((q) =>
        (q['question_ja'] as String).contains('125cc') ||
        (q['question_vi'] as String).contains('125cc')), isTrue);
    expect(gentsukiQuestions.any((q) =>
        (q['question_ja'] as String).contains('4.0kW')), isTrue);
  });
}
