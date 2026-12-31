import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/data/driving_license_question_bank.dart';

DrivingLicenseQuestion _q(String id, String topic, bool answer) =>
    DrivingLicenseQuestion(
      id: id,
      category: 'honmen',
      topic: topic,
      difficulty: 'normal',
      format: 'true_false',
      questionJa: '質問',
      questionVi: 'Câu hỏi',
      choices: const [],
      correctAnswer: answer,
      explanationVi: '',
      sourceIds: const ['s'],
      updatedAt: DateTime(2026),
      status: 'active',
    );

void main() {
  group('selectBalancedDrivingQuestions', () {
    test('caps true-answer share near 60 percent, one question per topic', () {
      final pool = <DrivingLicenseQuestion>[
        for (var i = 0; i < 90; i++) _q('t$i', 'topic-t$i', true),
        for (var i = 0; i < 10; i++) _q('f$i', 'topic-f$i', false),
      ];
      final picked = selectBalancedDrivingQuestions(
        pool,
        count: 50,
        random: math.Random(7),
      );
      expect(picked.length, 50);
      // Only 10 false topics exist, so all of them are used.
      expect(picked.where((q) => !q.correctAnswer).length, 10);
      expect(picked.map((q) => q.topic).toSet().length, 50);
    });

    test('reaches about 40 percent false when the bank allows it', () {
      final pool = <DrivingLicenseQuestion>[
        for (var i = 0; i < 60; i++) _q('t$i', 'topic-t$i', true),
        for (var i = 0; i < 60; i++) _q('f$i', 'topic-f$i', false),
      ];
      final picked = selectBalancedDrivingQuestions(
        pool,
        count: 50,
        random: math.Random(7),
      );
      expect(picked.length, 50);
      expect(picked.where((q) => !q.correctAnswer).length, 20);
    });

    test('never repeats a topic even when both variants exist', () {
      final pool = <DrivingLicenseQuestion>[
        for (var i = 0; i < 30; i++) ...[
          _q('t$i', 'topic-$i', true),
          _q('f$i', 'topic-$i', false),
        ],
      ];
      final picked = selectBalancedDrivingQuestions(
        pool,
        count: 30,
        random: math.Random(7),
      );
      expect(picked.length, 30);
      expect(picked.map((q) => q.topic).toSet().length, 30);
      expect(picked.where((q) => !q.correctAnswer).length, 12);
    });
  });
}
