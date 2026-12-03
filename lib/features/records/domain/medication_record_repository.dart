import 'medication_record.dart';

/// 서버에 저장된 내 복용 기록(백엔드 #102, #103).
/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
/// 상세, 삭제, 제목 수정 API는 아직 없다.
abstract interface class MedicationRecordRepository {
  /// 최신순(확인 시각, 같으면 나중에 저장한 것). 순서는 서버가 정한다.
  Future<List<MedicationRecord>> fetchRecords();

  /// 확인한 약을 저장하고 기록 id를 돌려준다. [drugs]는 1~50개.
  Future<String> saveRecord({
    required DateTime takenAt,
    required List<RecordDrugInput> drugs,
  });
}
