import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('driving-license sample questions have traceable official sources', () async {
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
      expect(uri.host, 'www.npa.go.jp');
      expect(source['authority'], contains('警察庁'));
      expect(DateTime.tryParse(source['accessed_at'] as String), isNotNull);
    }

    final questions = data['questions'] as List<dynamic>;
    expect(questions, hasLength(3));
    final questionIds = <String>{};
    for (final rawQuestion in questions) {
      final question = rawQuestion as Map<String, dynamic>;
      expect(questionIds.add(question['id'] as String), isTrue);
      expect(
        ['karimen', 'honmen', 'gentsuki'],
        contains(question['category']),
      );
      expect(question['question_ja'], isNotEmpty);
      expect(question['question_vi'], isNotEmpty);
      expect(question['explanation_vi'], isNotEmpty);
      expect(DateTime.tryParse(question['updated_at'] as String), isNotNull);
      final choices = question['choices'] as List<dynamic>;
      expect(choices.length, greaterThanOrEqualTo(2));
      final choiceIds = choices
          .map((choice) => (choice as Map<String, dynamic>)['id'])
          .toSet();
      expect(choiceIds, contains(question['correct_answer']));
      final refs = question['source_ids'] as List<dynamic>;
      expect(refs, isNotEmpty);
      for (final ref in refs) {
        expect(sourceIds, contains(ref));
      }
    }
    expect(
      questions.map((q) => (q as Map<String, dynamic>)['category']).toSet(),
      containsAll(['karimen', 'honmen', 'gentsuki']),
    );
  });
}
