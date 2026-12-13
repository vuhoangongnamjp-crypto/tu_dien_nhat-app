class DokkaiCleanOption {
  final int index;
  final String text;

  DokkaiCleanOption({required this.index, required this.text});

  factory DokkaiCleanOption.fromJson(Map<String, dynamic> json) {
    return DokkaiCleanOption(
      index: json['index'] as int? ?? 0,
      text: json['text'] as String? ?? '',
    );
  }
}

class DokkaiCleanQuestion {
  final String question;
  final List<DokkaiCleanOption> options;

  DokkaiCleanQuestion({required this.question, required this.options});

  factory DokkaiCleanQuestion.fromJson(Map<String, dynamic> json) {
    final opts = (json['options'] as List<dynamic>? ?? [])
        .map((e) => DokkaiCleanOption.fromJson(e as Map<String, dynamic>))
        .toList();
    return DokkaiCleanQuestion(
      question: json['question'] as String? ?? '',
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
    return DokkaiCleanItem(
      id: json['id'] as int? ?? 0,
      level: json['level'] as String? ?? 'N3',
      title: json['title'] as String? ?? '',
      passageJp: json['passage_jp'] as String? ?? '',
      translationVi: json['translation_vi'] as String? ?? '',
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((e) => DokkaiCleanQuestion.fromJson(e as Map<String, dynamic>))
          .toList(),
      answerKey: (json['answer_key'] as List<dynamic>? ?? [])
          .map((e) => e as int)
          .toList(),
      notesVi: json['notes_vi'] as String? ?? '',
    );
  }
}
