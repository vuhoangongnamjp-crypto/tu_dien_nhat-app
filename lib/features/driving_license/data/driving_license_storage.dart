import 'dart:convert';

const drivingLicenseStorageVersion = 2;
const _versionKey = 'minami_driving_license_storage_version';
const _historyKey = 'minami_driving_license_exam_history';
const _wrongKey = 'minami_driving_license_wrong_questions';
const _bestScoresKey = 'minami_driving_license_best_scores';
const _backupPrefix = 'minami_driving_license_backup_v1';

abstract class DrivingLicenseKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}
abstract class DrivingLicenseStorageAdapter {
  Future<void> migrate();
  Future<List<DrivingExamHistoryRecord>> readHistory();
  Future<void> saveHistory(DrivingExamHistoryRecord record);
  Future<List<DrivingWrongQuestionRecord>> readWrongQuestions();
  Future<Map<String, int>> readBestScores();
  Future<void> saveBestScore(String category, int scorePercent);
  Future<void> recordAnswer(String questionId, {required bool correct, DateTime? at});
  Future<void> closeWrongQuestion(String questionId, {DateTime? at});
  Future<void> retireQuestion(String questionId);
}
/// Web and mobile supply their own key-value backend; the data contract stays identical.
class WebDrivingLicenseStorageAdapter extends JsonDrivingLicenseStorageAdapter {
  WebDrivingLicenseStorageAdapter(super.store);
}
class MobileDrivingLicenseStorageAdapter extends JsonDrivingLicenseStorageAdapter {
  MobileDrivingLicenseStorageAdapter(super.store);
}
class JsonDrivingLicenseStorageAdapter implements DrivingLicenseStorageAdapter {
  final DrivingLicenseKeyValueStore store;
  JsonDrivingLicenseStorageAdapter(this.store);

  @override
  Future<void> migrate() async {
    final rawVersion = await store.read(_versionKey);
    final version = int.tryParse(rawVersion ?? '1') ?? 1;
    if (version > drivingLicenseStorageVersion || version < 1) {
      throw FormatException('Unsupported driving-license storage version: $version');
    }
    if (version == drivingLicenseStorageVersion) return;
    final oldHistory = await store.read(_historyKey);
    final oldWrong = await store.read(_wrongKey);
    // Preserve original payloads before attempting any transformation.
    if (oldHistory != null) await store.write('$_backupPrefix.history', oldHistory);
    if (oldWrong != null) await store.write('$_backupPrefix.wrong', oldWrong);
    final history = _decodeList(oldHistory).map(_migrateHistory).toList();
    final wrong = _decodeList(oldWrong).map(_migrateWrong).toList();
    await store.write(_historyKey, jsonEncode(history));
    await store.write(_wrongKey, jsonEncode(wrong));
    // Version marker is written last; interrupted migration can safely retry.
    await store.write(_versionKey, '$drivingLicenseStorageVersion');
  }

  List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('Stored data must be a JSON list');
    return decoded.map((v) => Map<String, dynamic>.from(v as Map)).toList();
  }
  Map<String, dynamic> _migrateHistory(Map<String, dynamic> row) => {
    'id': row['id']?.toString() ?? 'legacy-${row['question_id'] ?? DateTime.now().microsecondsSinceEpoch}',
    'category': row['category']?.toString() ?? 'unknown',
    'question_ids': (row['question_ids'] is List ? row['question_ids'] as List : [row['question_id'] ?? '']).where((v) => v.toString().isNotEmpty).map((v) => v.toString()).toList(),
    'responses': row['responses'] is Map ? row['responses'] : <String, dynamic>{},
    'correct_count': row['correct_count'] is int ? row['correct_count'] : 0,
    'total': row['total'] is int ? row['total'] : 0,
    'completed_at': row['completed_at']?.toString() ?? DateTime.now().toUtc().toIso8601String(),
    'storage_version': drivingLicenseStorageVersion,
  };
  Map<String, dynamic> _migrateWrong(Map<String, dynamic> row) => {
    'question_id': (row['question_id'] ?? row['id'] ?? '').toString(),
    'wrong_count': row['wrong_count'] is int ? row['wrong_count'] : 1,
    'last_wrong_at': row['last_wrong_at']?.toString() ?? DateTime.now().toUtc().toIso8601String(),
    'status': row['status']?.toString() == 'retired' ? 'retired' : 'active',
    'last_reviewed_at': row['last_reviewed_at']?.toString(),
  };

  @override
  Future<List<DrivingExamHistoryRecord>> readHistory() async {
    await migrate();
    return _decodeList(await store.read(_historyKey)).map(DrivingExamHistoryRecord.fromJson).toList();
  }
  @override
  Future<void> saveHistory(DrivingExamHistoryRecord record) async {
    final rows = await readHistory();
    await store.write(_historyKey, jsonEncode([...rows.where((r) => r.id != record.id).map((r) => r.toJson()), record.toJson()]));
  }
  @override
  Future<List<DrivingWrongQuestionRecord>> readWrongQuestions() async {
    await migrate();
    return _decodeList(await store.read(_wrongKey)).map(DrivingWrongQuestionRecord.fromJson).toList();
  }

  @override
  Future<Map<String, int>> readBestScores() async {
    await migrate();
    final raw = await store.read(_bestScoresKey);
    if (raw == null || raw.isEmpty) return <String, int>{};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Best scores must be a JSON object');
    return decoded.map((key, value) => MapEntry(key.toString(), (value as num).toInt()));
  }

  @override
  Future<void> saveBestScore(String category, int scorePercent) async {
    if (category.isEmpty || scorePercent < 0 || scorePercent > 100) {
      throw ArgumentError('A category and a score from 0 to 100 are required');
    }
    final scores = await readBestScores();
    final previous = scores[category] ?? 0;
    if (scorePercent > previous) {
      scores[category] = scorePercent;
      await store.write(_bestScoresKey, jsonEncode(scores));
    }
  }
  @override
  Future<void> recordAnswer(String questionId, {required bool correct, DateTime? at}) async {
    final rows = await readWrongQuestions();
    final index = rows.indexWhere((r) => r.questionId == questionId);
    if (correct) {
      if (index >= 0 && rows[index].status != 'retired') {
        final updated = rows[index].copyWith(status: 'resolved', lastReviewedAt: at ?? DateTime.now().toUtc());
        rows[index] = updated;
      }
    } else if (index >= 0) {
      rows[index] = rows[index].copyWith(wrongCount: rows[index].wrongCount + 1, lastWrongAt: at ?? DateTime.now().toUtc(), status: 'active');
    } else {
      rows.add(DrivingWrongQuestionRecord(questionId: questionId, wrongCount: 1, lastWrongAt: at ?? DateTime.now().toUtc(), status: 'active'));
    }
    await store.write(_wrongKey, jsonEncode(rows.map((r) => r.toJson()).toList()));
  }
  @override
  Future<void> closeWrongQuestion(String questionId, {DateTime? at}) async {
    final rows = await readWrongQuestions();
    final index = rows.indexWhere((r) => r.questionId == questionId && r.status != 'retired');
    if (index < 0) return;
    rows[index] = rows[index].copyWith(status: 'resolved', lastReviewedAt: at ?? DateTime.now().toUtc());
    await store.write(_wrongKey, jsonEncode(rows.map((r) => r.toJson()).toList()));
  }
  @override
  Future<void> retireQuestion(String questionId) async {
    final rows = await readWrongQuestions();
    final index = rows.indexWhere((r) => r.questionId == questionId);
    if (index < 0) return;
    rows[index] = rows[index].copyWith(status: 'retired');
    await store.write(_wrongKey, jsonEncode(rows.map((r) => r.toJson()).toList()));
  }
}
class DrivingExamHistoryRecord {
  final String id, category;
  final List<String> questionIds;
  final Map<String, bool> responses;
  final int correctCount, total;
  final DateTime completedAt;
  const DrivingExamHistoryRecord({required this.id, required this.category, required this.questionIds, required this.responses, required this.correctCount, required this.total, required this.completedAt});
  factory DrivingExamHistoryRecord.fromJson(Map<String, dynamic> j) => DrivingExamHistoryRecord(
    id: j['id'].toString(), category: j['category'].toString(),
    questionIds: (j['question_ids'] as List? ?? []).map((v) => v.toString()).toList(),
    responses: (j['responses'] as Map? ?? {}).map((k,v) => MapEntry(k.toString(), v == true)),
    correctCount: j['correct_count'] as int? ?? 0, total: j['total'] as int? ?? 0,
    completedAt: DateTime.parse(j['completed_at'].toString()));
  Map<String, dynamic> toJson() => {'id':id,'category':category,'question_ids':questionIds,'responses':responses,'correct_count':correctCount,'total':total,'completed_at':completedAt.toUtc().toIso8601String(),'storage_version':drivingLicenseStorageVersion};
}
class DrivingWrongQuestionRecord {
  final String questionId, status;
  final int wrongCount;
  final DateTime lastWrongAt;
  final DateTime? lastReviewedAt;
  const DrivingWrongQuestionRecord({required this.questionId, required this.wrongCount, required this.lastWrongAt, this.status='active', this.lastReviewedAt});
  DrivingWrongQuestionRecord copyWith({int? wrongCount, DateTime? lastWrongAt, String? status, DateTime? lastReviewedAt}) => DrivingWrongQuestionRecord(questionId:questionId, wrongCount:wrongCount??this.wrongCount, lastWrongAt:lastWrongAt??this.lastWrongAt, status:status??this.status, lastReviewedAt:lastReviewedAt??this.lastReviewedAt);
  factory DrivingWrongQuestionRecord.fromJson(Map<String,dynamic> j) => DrivingWrongQuestionRecord(questionId:j['question_id'].toString(), wrongCount:j['wrong_count'] as int? ?? 1, lastWrongAt:DateTime.parse(j['last_wrong_at'].toString()), status:j['status']?.toString()??'active', lastReviewedAt:j['last_reviewed_at']==null?null:DateTime.tryParse(j['last_reviewed_at'].toString()));
  Map<String,dynamic> toJson()=>{'question_id':questionId,'wrong_count':wrongCount,'last_wrong_at':lastWrongAt.toUtc().toIso8601String(),'status':status,'last_reviewed_at':lastReviewedAt?.toUtc().toIso8601String()};
}
class MemoryDrivingLicenseKeyValueStore implements DrivingLicenseKeyValueStore {
  final Map<String,String> values;
  MemoryDrivingLicenseKeyValueStore([Map<String,String>? initial]):values=Map.of(initial??{});
  @override Future<String?> read(String key) async=>values[key];
  @override Future<void> write(String key,String value) async{values[key]=value;}
  @override Future<void> delete(String key) async{values.remove(key);}
}
