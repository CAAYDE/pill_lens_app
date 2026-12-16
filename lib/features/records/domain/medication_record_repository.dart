import 'medication_record.dart';

/// 서버에 저장된 내 복용 기록(백엔드 #102, #103, #105).
/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
abstract interface class MedicationRecordRepository {
  /// 최신순(확인 시각, 같으면 나중에 저장한 것). 순서는 서버가 정한다.
  Future<List<MedicationRecord>> fetchRecords();

  /// 기록의 약(itemSeq)마다 병용금기로 등록된 내 약(서버 #108). 없는 약은 빈 목록.
  /// 같은 기록의 약은 기간과 상관없이, 다른 기록과 처방의 약은 복용 기간이 겹칠 때만 대조한다.
  /// 없는 기록이면 MEDICATION_RECORD_NOT_FOUND.
  Future<Map<String, List<CombinationWarning>>> fetchCombinationWarnings(
    String id,
  );

  /// 확인한 약을 저장하고 기록 id를 돌려준다. [drugs]는 1~50개.
  Future<String> saveRecord({
    required DateTime takenAt,
    required List<RecordDrugInput> drugs,
  });

  /// 2-2-a 기록 제목 바꾸기. [title]이 null이면 제목을 지워 화면이 다시 확인 시각을 보인다.
  /// 서버가 앞뒤 공백을 지우고 30자까지 받는다. 없는 기록이면 MEDICATION_RECORD_NOT_FOUND.
  Future<void> renameRecord(String id, String? title);

  /// 2-2-d 기록과 그 안의 약을 지운다. 없는 기록이면 MEDICATION_RECORD_NOT_FOUND.
  Future<void> deleteRecord(String id);
}
