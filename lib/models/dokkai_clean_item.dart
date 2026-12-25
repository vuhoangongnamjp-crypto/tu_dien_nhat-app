class DokkaiSpeakingPhrase {
  final String japanese;
  final String reading;
  final String meaningVi;

  const DokkaiSpeakingPhrase({
    required this.japanese,
    required this.reading,
    required this.meaningVi,
  });

  factory DokkaiSpeakingPhrase.fromJson(Map<String, dynamic> json) =>
      DokkaiSpeakingPhrase(
        japanese: json['japanese']?.toString() ?? '',
        reading: json['reading']?.toString() ?? '',
        meaningVi: json['meaning_vi']?.toString() ?? '',
      );
}

class DokkaiSpeakingPractice {
  final String scenarioVi;
  final String dialogueJp;
  final String dialogueVi;
  final String challengeVi;
  final List<DokkaiSpeakingPhrase> keyPhrases;

  const DokkaiSpeakingPractice({
    required this.scenarioVi,
    required this.dialogueJp,
    required this.dialogueVi,
    required this.challengeVi,
    required this.keyPhrases,
  });

  factory DokkaiSpeakingPractice.fromJson(Map<String, dynamic> json) {
    final rawPhrases = json['key_phrases'];
    final phrases = rawPhrases is List
        ? rawPhrases
            .whereType<Map>()
            .map((item) => DokkaiSpeakingPhrase.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .toList(growable: false)
        : <DokkaiSpeakingPhrase>[];
    return DokkaiSpeakingPractice(
      scenarioVi: json['scenario_vi']?.toString() ?? '',
      dialogueJp: json['dialogue_jp']?.toString() ?? '',
      dialogueVi: json['dialogue_vi']?.toString() ?? '',
      challengeVi: json['challenge_vi']?.toString() ?? '',
      keyPhrases: phrases,
    );
  }
}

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
  final String notesVi;\n  final DokkaiSpeakingPractice? speakingPractice;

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
      notesVi: json['notes_vi']?.toString() ?? '',\n      speakingPractice: json['speaking_practice'] is Map\n          ? DokkaiSpeakingPractice.fromJson(\n              Map<String, dynamic>.from(json['speaking_practice'] as Map),\n            )\n          : null,
    );
  }
}
