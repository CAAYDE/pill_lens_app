import 'medication_record.dart';

/// 서버에 저장된 내 복용 기록(백엔드 #102, #103).
/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
abstract interface class MedicationRecordRepository {
  /// 최신순(확인 시각, 같으면 나중에 저장한 것). 순서는 서버가 정한다.
  Future<List<MedicationRecord>> fetchRecords();

  /// 확인한 약을 저장하고 기록 id를 돌려준다. [drugs]는 1~50개.
  Future<String> saveRecord({
    required DateTime takenAt,
    required List<RecordDrugInput> drugs,
  });

  /// 2-2-a 기록 제목 바꾸기. 서버 API가 아직 없으면 [RecordEditUnavailable].
  Future<void> renameRecord(String id, String title);

  /// 2-2-d 기록 지우기. 서버 API가 아직 없으면 [RecordEditUnavailable].
  Future<void> deleteRecord(String id);
}

/// 제목 수정, 삭제 API가 아직 없어 할 수 없을 때(백엔드 #103 「나중에 할 것」).
/// 화면은 「준비 중」으로 안내하고 아무것도 바꾸지 않는다.
class RecordEditUnavailable implements Exception {
  const RecordEditUnavailable();
}
