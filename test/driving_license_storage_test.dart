import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/data/driving_license_storage.dart';
void main() {
  test('migrates legacy records once and retains backups', () async {
    final store=MemoryDrivingLicenseKeyValueStore({
      'minami_driving_license_exam_history':jsonEncode([{'id':'old','question_id':'q1','category':'honmen'}]),
      'minami_driving_license_wrong_questions':jsonEncode([{'question_id':'q1'}]),
    });
    final adapter=MobileDrivingLicenseStorageAdapter(store);
    await adapter.migrate(); await adapter.migrate();
    expect(await store.read('minami_driving_license_storage_version'),'2');
    expect(await store.read('minami_driving_license_backup_v1.history'),isNotNull);
    expect((await adapter.readHistory()).single.questionIds,['q1']);
  });
  test('wrong answers accumulate; correct review resolves; wrong again reopens', () async {
    final adapter=WebDrivingLicenseStorageAdapter(MemoryDrivingLicenseKeyValueStore());
    await adapter.recordAnswer('q1',correct:false);
    await adapter.recordAnswer('q1',correct:false);
    expect((await adapter.readWrongQuestions()).single.wrongCount,2);
    await adapter.recordAnswer('q1',correct:true);
    expect((await adapter.readWrongQuestions()).single.status,'resolved');
    await adapter.recordAnswer('q1',correct:false);
    expect((await adapter.readWrongQuestions()).single.status,'active');
    expect((await adapter.readWrongQuestions()).single.wrongCount,3);
  });
  test('retired questions stay in review history but are marked retired', () async {
    final adapter=MobileDrivingLicenseStorageAdapter(MemoryDrivingLicenseKeyValueStore());
    await adapter.recordAnswer('q9',correct:false);
    await adapter.retireQuestion('q9');
    final record=(await adapter.readWrongQuestions()).single;
    expect(record.questionId,'q9'); expect(record.status,'retired');
    await adapter.recordAnswer('q9',correct:true);
    expect((await adapter.readWrongQuestions()).single.status,'retired');
  });
  test('history writes are idempotent by exam id', () async {
    final adapter=WebDrivingLicenseStorageAdapter(MemoryDrivingLicenseKeyValueStore());
    final record=DrivingExamHistoryRecord(id:'e1',category:'karimen',questionIds:['q1'],responses:{'q1':true},correctCount:1,total:1,completedAt:DateTime.utc(2026));
    await adapter.saveHistory(record); await adapter.saveHistory(record);
    expect(await adapter.readHistory(),hasLength(1));
  });
  test('best score persists per category and never decreases', () async {
    final store = MemoryDrivingLicenseKeyValueStore();
    final adapter = WebDrivingLicenseStorageAdapter(store);
    await adapter.saveBestScore('karimen', 76);
    await adapter.saveBestScore('karimen', 68);
    await adapter.saveBestScore('honmen', 91);
    expect(await adapter.readBestScores(), {'karimen': 76, 'honmen': 91});

    final restored = WebDrivingLicenseStorageAdapter(store);
    expect(await restored.readBestScores(), {'karimen': 76, 'honmen': 91});
    await expectLater(adapter.saveBestScore('karimen', 101), throwsArgumentError);
  });

}
