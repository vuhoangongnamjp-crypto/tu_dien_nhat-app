/// Pure-Dart exam domain models and scoring. No Flutter/UI dependencies.
class DrivingExamQuestion {
  final String id;
  final String category;
  final String status;
  final bool correctAnswer;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  const DrivingExamQuestion({required this.id, required this.category, required this.status, required this.correctAnswer, this.effectiveFrom, this.effectiveTo});
  bool isEligible(DateTime at) => status == 'active' &&
      (effectiveFrom == null || !at.isBefore(effectiveFrom!)) &&
      (effectiveTo == null || !at.isAfter(effectiveTo!));
}
class DrivingExamAnswer {
  final String questionId;
  final bool selected;
  final bool correct;
  const DrivingExamAnswer({required this.questionId, required this.selected, required this.correct});
}
class DrivingExamResult {
  final List<DrivingExamAnswer> answers;
  final int correctCount;
  final int total;
  final double scorePercent;
  final bool passed;
  const DrivingExamResult({required this.answers, required this.correctCount, required this.total, required this.scorePercent, required this.passed});
}
class DrivingExamEngine {
  const DrivingExamEngine();
  List<DrivingExamQuestion> eligibleQuestions(Iterable<DrivingExamQuestion> questions, {required String category, DateTime? at}) {
    final date = at ?? DateTime.now();
    return List.unmodifiable(questions.where((q) => q.category == category && q.isEligible(date)));
  }
  DrivingExamResult score(Iterable<DrivingExamQuestion> questions, Map<String, bool> responses, {double passPercent = 90}) {
    if (passPercent <= 0 || passPercent > 100) throw ArgumentError.value(passPercent, 'passPercent');
    final active = questions.where((q) => q.status == 'active').toList(growable: false);
    if (active.isEmpty) throw ArgumentError('Cannot score an empty exam');
    final ids = active.map((q) => q.id).toSet();
    if (ids.length != active.length) throw ArgumentError('Duplicate question id in exam');
    if (responses.keys.any((id) => !ids.contains(id))) throw ArgumentError('Response contains an unknown question id');
    final answers = active.map((q) {
      final selected = responses[q.id];
      return DrivingExamAnswer(questionId: q.id, selected: selected ?? false, correct: selected != null && selected == q.correctAnswer);
    }).toList(growable: false);
    final correct = answers.where((a) => a.correct).length;
    final percent = correct * 100 / active.length;
    return DrivingExamResult(answers: answers, correctCount: correct, total: active.length, scorePercent: percent, passed: percent >= passPercent);
  }
}
