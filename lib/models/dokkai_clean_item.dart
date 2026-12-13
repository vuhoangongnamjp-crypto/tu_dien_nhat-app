class DokkaiCleanOption {
  final int index;
  final String text;

  DokkaiCleanOption({required this.index, required this.text});

  factory DokkaiCleanOption.fromJson(Map<String, dynamic> json) {
    final rawIndex = json['index'];
    final parsedIndex = rawIndex is int
        ? rawIndex
        : int.tryParse(rawIndex?.toString() ?? '') ?? 0;
    return DokkaiCleanOption(
      index: parsedIndex,
      text: json['text']?.toString() ?? '',
    );
  }
}

class DokkaiCleanQuestion {
  final String question;
  final List<DokkaiCleanOption> options;

  DokkaiCleanQuestion({required this.question, required this.options});

  factory DokkaiCleanQuestion.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'] as List<dynamic>? ?? [];
    final opts = rawOpts
        .where((e) => e is Map)
        .map((e) => DokkaiCleanOption.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return DokkaiCleanQuestion(
      question: json['question']?.toString() ?? '',
      options: opts,
    );
  }
}

class DokkaiCleanItem {
  final int id;
  final String level;
  final String title;
  final String passageJp;
  final String translationVi;
  final List<DokkaiCleanQuestion> questions;
  final List<int> answerKey;
  final String notesVi;

  DokkaiCleanItem({
    required this.id,
    required this.level,
    required this.title,
    required this.passageJp,
    required this.translationVi,
    required this.questions,
    required this.answerKey,
    required this.notesVi,
  });

  factory DokkaiCleanItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final parsedId =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final rawAnswers = json['answer_key'] as List<dynamic>? ?? [];
    final parsedAnswers = rawAnswers
        .map((e) => e is int ? e : int.tryParse(e?.toString() ?? '') ?? -1)
        .where((v) => v >= 0)
        .toList();

    final rawQuestions = json['questions'] as List<dynamic>? ?? [];
    final parsedQuestions = rawQuestions
        .where((e) => e is Map)
        .map((e) => DokkaiCleanQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    return DokkaiCleanItem(
      id: parsedId,
      level: json['level']?.toString() ?? 'N3',
      title: json['title']?.toString() ?? '',
      passageJp: json['passage_jp']?.toString() ?? '',
      translationVi: json['translation_vi']?.toString() ?? '',
      questions: parsedQuestions,
      answerKey: parsedAnswers,
      notesVi: json['notes_vi']?.toString() ?? '',
    );
  }
}
