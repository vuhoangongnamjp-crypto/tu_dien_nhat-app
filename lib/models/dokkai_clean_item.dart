class DokkaiCleanOption {
  final int index;
  final String text;

  const DokkaiCleanOption({
    required this.index,
    required this.text,
  });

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
  final String explanationVi;

  const DokkaiCleanQuestion({
    required this.question,
    required this.options,
    this.explanationVi = '',
  });

  factory DokkaiCleanQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];

    final options = <DokkaiCleanOption>[];

    if (rawOptions is List) {
      for (final entry in rawOptions) {
        if (entry is Map) {
          options.add(
            DokkaiCleanOption.fromJson(
              Map<String, dynamic>.from(entry),
            ),
          );
        }
      }
    }

    return DokkaiCleanQuestion(
      question: json['question']?.toString() ?? '',
      options: options,
      explanationVi: json['explanation_vi']?.toString() ?? '',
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

  const DokkaiCleanItem({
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

    final id =
        rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final rawAnswers = json['answer_key'];
    final answers = <int>[];

    if (rawAnswers is List) {
      for (final value in rawAnswers) {
        final answer =
            value is int ? value : int.tryParse(value?.toString() ?? '');

        if (answer != null && answer >= 0) {
          answers.add(answer);
        }
      }
    }

    final rawQuestions = json['questions'];
    final questions = <DokkaiCleanQuestion>[];

    if (rawQuestions is List) {
      for (final entry in rawQuestions) {
        if (entry is Map) {
          questions.add(
            DokkaiCleanQuestion.fromJson(
              Map<String, dynamic>.from(entry),
            ),
          );
        }
      }
    }

    return DokkaiCleanItem(
      id: id,
      level: json['level']?.toString() ?? 'N3',
      title: json['title']?.toString() ?? '',
      passageJp: json['passage_jp']?.toString() ?? '',
      translationVi: json['translation_vi']?.toString() ?? '',
      questions: questions,
      answerKey: answers,
      notesVi: json['notes_vi']?.toString() ?? '',
    );
  }
}
