import 'dart:convert';

import 'package:flutter/services.dart';

const drivingLicenseQuestionStatuses = <String>{'active', 'retired', 'draft'};

class DrivingLicenseSource {
  final String id;
  final String authority;
  final String title;
  final Uri url;
  final DateTime accessedAt;
  final DateTime? effectiveDate;
  final String status;

  const DrivingLicenseSource({
    required this.id,
    required this.authority,
    required this.title,
    required this.url,
    required this.accessedAt,
    this.effectiveDate,
    this.status = 'active',
  });

  factory DrivingLicenseSource.fromJson(Map<String, dynamic> json) {
    final uri = Uri.tryParse(json['url']?.toString() ?? '');
    final accessedAt = DateTime.tryParse(json['accessed_at']?.toString() ?? '');
    final status = json['status']?.toString() ?? 'active';
    if (uri == null || uri.scheme != 'https' || accessedAt == null ||
        !drivingLicenseQuestionStatuses.contains(status)) {
      throw const FormatException('Invalid driving-license source metadata');
    }
    return DrivingLicenseSource(
      id: json['id']?.toString() ?? '',
      authority: json['authority']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      url: uri,
      accessedAt: accessedAt,
      effectiveDate: DateTime.tryParse(json['effective_date']?.toString() ?? ''),
      status: status,
    );
  }
}

class DrivingLicenseChoice {
  final String id;
  final bool value;
  final String textJa;
  final String textVi;

  const DrivingLicenseChoice({
    required this.id,
    required this.value,
    required this.textJa,
    required this.textVi,
  });

  factory DrivingLicenseChoice.fromJson(Map<String, dynamic> json, {required int schemaVersion}) {
    final id = json['id']?.toString() ?? '';
    final rawValue = json['value'];
    // Schema v1 stored the boolean identity in the string choice id.
    final value = rawValue is bool ? rawValue : (schemaVersion == 1 && id == 'true');
    if (id != 'true' && id != 'false') {
      throw const FormatException('True/false choice id must be true or false');
    }
    if (schemaVersion >= 2 && rawValue is! bool) {
      throw const FormatException('Schema v2 choice value must be boolean');
    }
    return DrivingLicenseChoice(
      id: id,
      value: value,
      textJa: json['text_ja']?.toString() ?? '',
      textVi: json['text_vi']?.toString() ?? '',
    );
  }
}

class DrivingLicenseQuestion {
  final String id;
  final String category;
  final String topic;
  final String difficulty;
  final String format;
  final String questionJa;
  final String questionVi;
  final List<DrivingLicenseChoice> choices;
  final bool correctAnswer;
  final String explanationVi;
  final String? explanationJa;
  final List<String> sourceIds;
  final String? sceneGroupId;
  final DateTime updatedAt;
  final DateTime? lawEffectiveFrom;
  final DateTime? lawEffectiveTo;
  final String status;
  final bool verified;
  final List<Map<String, dynamic>> sourceMetadata;

  const DrivingLicenseQuestion({
    required this.id,
    required this.category,
    required this.topic,
    required this.difficulty,
    required this.format,
    required this.questionJa,
    required this.questionVi,
    required this.choices,
    required this.correctAnswer,
    required this.explanationVi,
    this.explanationJa,
    required this.sourceIds,
    required this.updatedAt,
    required this.status,
    this.verified = false,
    this.sceneGroupId,
    this.lawEffectiveFrom,
    this.lawEffectiveTo,
    this.sourceMetadata = const [],
  });

  factory DrivingLicenseQuestion.fromJson(Map<String, dynamic> json, {required int schemaVersion}) {
    final rawChoices = json['choices'];
    if (rawChoices is! List || rawChoices.length != 2) {
      throw const FormatException('True/false question must have exactly two choices');
    }
    final choices = rawChoices.map((item) => DrivingLicenseChoice.fromJson(
      Map<String, dynamic>.from(item as Map), schemaVersion: schemaVersion,
    )).toList(growable: false);
    if (choices.map((choice) => choice.value).toSet().length != 2) {
      throw const FormatException('True/false choices must contain true and false');
    }

    final rawAnswer = json['correct_answer'];
    final bool answer;
    if (rawAnswer is bool) {
      answer = rawAnswer;
    } else if (schemaVersion == 1 && rawAnswer is String &&
        (rawAnswer == 'true' || rawAnswer == 'false')) {
      answer = rawAnswer == 'true';
    } else {
      throw const FormatException('Invalid true/false correct_answer');
    }
    final updatedAt = DateTime.tryParse(json['updated_at']?.toString() ?? '');
    final status = json['status']?.toString() ?? 'active';
    if (updatedAt == null || !drivingLicenseQuestionStatuses.contains(status)) {
      throw const FormatException('Invalid question date or status');
    }
    final from = DateTime.tryParse(json['law_effective_from']?.toString() ?? '');
    final to = DateTime.tryParse(json['law_effective_to']?.toString() ?? '');
    if (from != null && to != null && from.isAfter(to)) {
      throw const FormatException('law_effective_from must not be after law_effective_to');
    }
    return DrivingLicenseQuestion(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      topic: json['topic']?.toString() ?? '',
      difficulty: json['difficulty']?.toString() ?? '',
      format: json['format']?.toString() ?? 'true_false',
      questionJa: json['question_ja']?.toString() ?? '',
      questionVi: json['question_vi']?.toString() ?? '',
      choices: choices,
      correctAnswer: answer,
      explanationVi: json['explanation_vi']?.toString() ?? '',
      explanationJa: json['explanation_jp']?.toString(),
      sourceIds: (json['source_ids'] as List? ?? const []).map((v) => v.toString()).toList(growable: false),
      sceneGroupId: json['scene_group_id']?.toString(),
      updatedAt: updatedAt,
      lawEffectiveFrom: from,
      lawEffectiveTo: to,
      status: status,
      verified: json['verified'] == true,
      sourceMetadata: (json['source_metadata'] as List? ?? const [])
          .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList(growable: false),
    );
  }
}

class DrivingLicenseQuestionBank {
  final int schemaVersion;
  final List<DrivingLicenseSource> sources;
  final List<DrivingLicenseQuestion> questions;

  const DrivingLicenseQuestionBank({
    required this.schemaVersion,
    required this.sources,
    required this.questions,
  });

  factory DrivingLicenseQuestionBank.fromJson(Map<String, dynamic> json) {
    final rawVersion = json['schema_version'];
    final version = rawVersion is int ? rawVersion : 1;
    if (version != 1 && version != 2) {
      throw FormatException('Unsupported driving-license schema_version: $version');
    }
    final sourceRecords = (json['sources'] as List? ?? const [])
        .map((item) => DrivingLicenseSource.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
    final sourceIds = sourceRecords.map((source) => source.id).toSet();
    if (sourceIds.length != sourceRecords.length) {
      throw const FormatException('Duplicate driving-license source id');
    }
    final questions = (json['questions'] as List? ?? const [])
        .map((item) => DrivingLicenseQuestion.fromJson(
          Map<String, dynamic>.from(item as Map), schemaVersion: version,
        )).toList(growable: false);
    final questionIds = <String>{};
    for (final question in questions) {
      if (question.id.isEmpty || !questionIds.add(question.id)) {
        throw const FormatException('Missing or duplicate driving-license question id');
      }
      if (question.sourceIds.isEmpty || question.sourceIds.any((id) => !sourceIds.contains(id))) {
        throw FormatException('Question ${question.id} has missing or orphan source_ids');
      }
    }
    if (version == 2) {
      for (final question in questions) {
        if (question.status.isEmpty || !drivingLicenseQuestionStatuses.contains(question.status)) {
          throw FormatException('Question ${question.id} has invalid status');
        }
      }
    }
    return DrivingLicenseQuestionBank(schemaVersion: version, sources: sourceRecords, questions: questions);
  }

  static final Map<String, Future<DrivingLicenseQuestionBank>> _defaultCategoryCache = {};

  /// Loads only the small catalog manifest; question payloads remain unloaded.
  static Future<Map<String, dynamic>> loadCatalog({AssetBundle? bundle}) async {
    final raw = await (bundle ?? rootBundle).loadString(catalogAssetPath);
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Invalid driving-license catalog');
    return Map<String, dynamic>.from(decoded);
  }

  /// Loads and parses only the selected licence category.
  static Future<DrivingLicenseQuestionBank> loadCategory({
    AssetBundle? bundle,
    required String category,
  }) {
    final path = categoryAssetPaths[category];
    if (path == null) throw ArgumentError.value(category, 'category', 'Unsupported licence category');
    if (bundle != null) return _loadCategory(bundle, path);
    return _defaultCategoryCache.putIfAbsent(category, () => _loadCategory(rootBundle, path));
  }

  static Future<DrivingLicenseQuestionBank> _loadCategory(AssetBundle bundle, String path) async {
    final catalog = await loadCatalog(bundle: bundle);
    final raw = await bundle.loadString(path);
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Invalid driving-license category chunk');
    final chunk = Map<String, dynamic>.from(decoded);
    final combined = <String, dynamic>{
      'schema_version': chunk['schema_version'] ?? catalog['schema_version'],
      'sources': catalog['sources'] ?? const [],
      'questions': chunk['questions'] ?? const [],
    };
    return DrivingLicenseQuestionBank.fromJson(combined);
  }

  /// Backward-compatible full-bank loader for existing callers and regression tests.
  /// Normal app navigation should use loadCatalog() or loadCategory().
  static Future<DrivingLicenseQuestionBank> load({AssetBundle? bundle, String? assetPath}) async {
    if (assetPath != null) {
      final raw = await (bundle ?? rootBundle).loadString(assetPath);
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException('Invalid driving-license question bank root');
      return DrivingLicenseQuestionBank.fromJson(Map<String, dynamic>.from(decoded));
    }
    final catalog = await loadCatalog(bundle: bundle);
    final categories = await Future.wait(categoryAssetPaths.keys.map(
      (category) => loadCategory(bundle: bundle, category: category),
    ));
    return DrivingLicenseQuestionBank(
      schemaVersion: (catalog['schema_version'] as num?)?.toInt() ?? 1,
      sources: categories.first.sources,
      questions: categories.expand((bank) => bank.questions).toList(growable: false),
    );
  }

  static const catalogAssetPath = 'assets/driving_license/manifest.json';
  static const categoryAssetPaths = <String, String>{
    'karimen': 'assets/driving_license/karimen.json',
    'honmen': 'assets/driving_license/honmen.json',
    'gentsuki': 'assets/driving_license/gentsuki.json',
  };
  /// Retained for callers that explicitly need to read the archived monolithic v2 asset.
  static const assetPathDefault = 'assets/driving_license/sample_questions.json';
}
