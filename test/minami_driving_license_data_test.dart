import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/data/driving_license_question_bank.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('schema v2 bank has unique ids, valid statuses and traceable sources', () async {
    final bank = await DrivingLicenseQuestionBank.load();
    expect(bank.schemaVersion, 2);
    expect(bank.questions, hasLength(1188));
    expect(bank.questions.where((q) => q.category == 'karimen'), hasLength(300));
    expect(bank.questions.where((q) => q.category == 'honmen'), hasLength(600));
    expect(bank.questions.where((q) => q.category == 'gentsuki'), hasLength(288));
    expect(bank.questions.where((q) => q.id.contains('phase3-')), hasLength(6));
    expect(bank.questions.where((q) => q.id.contains('phase4-')), hasLength(54));
    expect(bank.questions.where((q) => q.id.contains('phase5-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase6-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase7-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase8-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase9-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase10-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase11-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase12-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase13-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase14-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase15-')), hasLength(45));
    expect(bank.questions.where((q) => q.id.contains('phase16-')), hasLength(31));
    expect(bank.questions.where((q) => q.id.contains('phase17-')), hasLength(30));
    expect(bank.questions.where((q) => q.id.contains('phase18-')), hasLength(47));
    expect(bank.questions.where((q) => q.id.contains('phase19-')), hasLength(30));
    expect(bank.questions.where((q) => q.id.startsWith('phase20-karimen-')), hasLength(59));
    expect(bank.questions.where((q) => q.id.startsWith('phase20-honmen-')), hasLength(357));
    expect(bank.questions.where((q) => q.id.startsWith('phase20-gentsuki-')), hasLength(49));
    expect(bank.questions.where((q) => q.category == 'karimen').map((q) => q.topic).toSet().length, greaterThanOrEqualTo(50));
    expect(bank.questions.where((q) => q.category == 'honmen').map((q) => q.topic).toSet().length, greaterThanOrEqualTo(100));
    expect(bank.questions.where((q) => q.category == 'gentsuki').map((q) => q.topic).toSet().length, greaterThanOrEqualTo(48));
    final prompts = bank.questions.map((q) => '${q.category}|${q.questionJa}').toSet();
    expect(prompts.length, bank.questions.length, reason: 'Question prompts must be unique within each licence category');
    final ids = bank.questions.map((q) => q.id).toSet();
    expect(ids.length, bank.questions.length);
    final sourceIds = bank.sources.map((s) => s.id).toSet();
    for (final question in bank.questions) {
      expect(question.status, isIn(drivingLicenseQuestionStatuses));
      expect(question.verified, isFalse, reason: 'No question may be marked verified without documented editorial review: ${question.id}');
      if (question.verified) {
        expect(question.explanationJa, isNotNull, reason: 'Verified questions need a Japanese explanation: ${question.id}');
        expect(question.explanationJa, isNotEmpty, reason: 'Verified questions need a non-empty Japanese explanation: ${question.id}');
        expect(question.sourceIds, isNotEmpty, reason: 'Verified questions need source references: ${question.id}');
      }
      expect(question.sourceIds, isNotEmpty);
      expect(question.sourceIds.every(sourceIds.contains), isTrue, reason: question.id);
      expect(question.choices.map((c) => c.value).toSet(), {true, false});
      expect(question.choices.length, 2);
      expect(question.sourceMetadata, isNotEmpty);
    }
  });

  test('official exam formats are distinct from MINAMI extended practice targets', () async {
    final data = await DrivingLicenseQuestionBank.loadCatalog();
    final official = data['official_exam_formats'] as Map<String, dynamic>;
    expect((official['karimen'] as Map)['question_count'], 50);
    expect((official['karimen'] as Map)['minutes'], 30);
    expect((official['honmen'] as Map)['question_count'], 95);
    expect((official['honmen'] as Map)['text_question_count'], 90);
    expect((official['honmen'] as Map)['illustration_question_count'], 5);
    expect((official['gentsuki'] as Map)['question_count'], 48);
    expect((official['gentsuki'] as Map)['text_question_count'], 46);
    expect((official['gentsuki'] as Map)['illustration_question_count'], 2);
    final targets = data['minami_practice_sets'] as Map<String, dynamic>;
    expect((targets['karimen'] as Map)['total_questions'], 300);
    expect((targets['honmen'] as Map)['total_questions'], 600);
    expect((targets['honmen'] as Map)['mode'], 'extended_practice');
    expect((targets['gentsuki'] as Map)['total_questions'], 288);
    expect(targets['total_questions'], 1188);
  });


  test('category loader reads only the selected question chunk', () async {
    final karimen = await DrivingLicenseQuestionBank.loadCategory(category: 'karimen');
    expect(karimen.questions, hasLength(300));
    expect(karimen.questions.every((q) => q.category == 'karimen'), isTrue);
    final gentsuki = await DrivingLicenseQuestionBank.loadCategory(category: 'gentsuki');
    expect(gentsuki.questions, hasLength(288));
    expect(gentsuki.questions.every((q) => q.category == 'gentsuki'), isTrue);
    expect(() => DrivingLicenseQuestionBank.loadCategory(category: 'unknown'), throwsArgumentError);
  });

  test('legacy v1 string answer and choice ids remain readable', () {
    final legacy = <String, dynamic>{
      'schema_version': 1,
      'sources': [{
        'id': 'legacy-source', 'authority': 'Police', 'title': 'Legacy',
        'url': 'https://www.npa.go.jp/example', 'accessed_at': '2026-01-01'
      }],
      'questions': [{
        'id': 'legacy-q', 'category': 'karimen', 'topic': 'signals',
        'difficulty': 'basic', 'format': 'true_false',
        'question_ja': '赤信号で止まる。', 'question_vi': 'Dừng khi đèn đỏ.',
        'choices': [
          {'id': 'true', 'text_ja': '正しい', 'text_vi': 'Đúng'},
          {'id': 'false', 'text_ja': '誤り', 'text_vi': 'Sai'}
        ],
        'correct_answer': 'true', 'explanation_vi': 'Giải thích.',
        'source_ids': ['legacy-source'], 'updated_at': '2026-01-01'
      }]
    };
    final bank = DrivingLicenseQuestionBank.fromJson(legacy);
    expect(bank.schemaVersion, 1);
    expect(bank.questions.single.correctAnswer, isTrue);
  });

  test('rejects duplicate question ids', () {
    final data = _validV2();
    data['questions'] = [data['questions'][0], data['questions'][0]];
    expect(() => DrivingLicenseQuestionBank.fromJson(data), throwsFormatException);
  });

  test('rejects orphan source_ids', () {
    final data = _validV2();
    (data['questions'][0] as Map<String, dynamic>)['source_ids'] = ['missing'];
    expect(() => DrivingLicenseQuestionBank.fromJson(data), throwsFormatException);
  });

  test('rejects unsupported schema version and invalid status', () {
    final unsupported = _validV2()..['schema_version'] = 3;
    expect(() => DrivingLicenseQuestionBank.fromJson(unsupported), throwsFormatException);
    final invalidStatus = _validV2();
    (invalidStatus['questions'][0] as Map<String, dynamic>)['status'] = 'obsolete';
    expect(() => DrivingLicenseQuestionBank.fromJson(invalidStatus), throwsFormatException);
  });

  test('asset metadata contains source status and new gentsuki effective date', () async {
    final data = await DrivingLicenseQuestionBank.loadCatalog();
    expect(data['schema_version'], 2);
    for (final source in data['sources'] as List) {
      expect(source['status'], isIn(drivingLicenseQuestionStatuses));
      expect(source['authority'], isNotEmpty);
      expect(source['title'], isNotEmpty);
      expect(source['url'], startsWith('https://'));
      expect(source['accessed_at'], isNotEmpty);
    }
    final gentsuki = await DrivingLicenseQuestionBank.loadCategory(category: 'gentsuki');
    final newStandard = gentsuki.questions.where((q) =>
      ['phase2-gentsuki-022', 'phase2-gentsuki-023', 'phase2-gentsuki-024'].contains(q.id));
    expect(newStandard, hasLength(3));
    for (final q in newStandard) {
      expect(q.lawEffectiveFrom?.toIso8601String().substring(0, 10), '2025-04-01');
      expect(q.lawEffectiveTo, isNull);
    }
  });
}

Map<String, dynamic> _validV2() => {
  'schema_version': 2,
  'sources': [{
    'id': 's1', 'authority': 'Police', 'title': 'Traffic rules',
    'url': 'https://www.npa.go.jp/example', 'accessed_at': '2026-01-01',
    'status': 'active'
  }],
  'questions': [{
    'id': 'q1', 'category': 'karimen', 'topic': 'signals',
    'difficulty': 'basic', 'format': 'true_false',
    'question_ja': '赤信号で止まる。', 'question_vi': 'Dừng khi đèn đỏ.',
    'choices': [
      {'id': 'true', 'value': true, 'text_ja': '正しい', 'text_vi': 'Đúng'},
      {'id': 'false', 'value': false, 'text_ja': '誤り', 'text_vi': 'Sai'}
    ],
    'correct_answer': true, 'explanation_vi': 'Giải thích.',
    'source_ids': ['s1'], 'updated_at': '2026-01-01', 'status': 'active',
    'source_metadata': []
  }]
};
