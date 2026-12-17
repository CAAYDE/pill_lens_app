// 복용 기록(백엔드 #102 저장, #103 목록). 사용자가 확인한 약만 들어 있다.
// 모르는 약, 후보로만 남긴 약, 검출 개수, 사진은 서버에 저장되지 않는다(#102).
import '../../capture/domain/identify_models.dart';

/// 약을 어떻게 확정했는지(`drugs[].method`).
enum ConfirmMethod {
  /// AI가 확정한 약을 그대로 저장(「찾았어요」).
  identified('IDENTIFIED'),

  /// 사용자가 후보 중에서 직접 고름(「직접 선택」, 1-1-2h).
  selected('SELECTED');

  const ConfirmMethod(this.wire);

  final String wire;

  /// 모르는 값은 [selected]로 본다(사용자가 확인한 약이라는 뜻은 같음).
  static ConfirmMethod fromWire(String? wire) =>
      values.firstWhere((value) => value.wire == wire, orElse: () => selected);
}

/// 저장할 약 하나. 복용 기간과 복용 방법은 보내지 않아 서버가 처방에서 채운다(#101 전 임시 규칙).
/// [pillIndex]는 [RecordInput.identifyId] 사진 속 알약 번호. 그 사진의 알약이 아니면 null.
typedef RecordDrugInput = ({
  String itemSeq,
  ConfirmMethod method,
  int? pillIndex,
});

/// 저장할 기록의 약과, 그 사진을 식별한 ID(학습용, 서버 #112). 연결할 식별이 없으면 [identifyId]는 null.
typedef RecordInput = ({String? identifyId, List<RecordDrugInput> drugs});

/// 기록 안의 약 하나.
class MedicationRecordDrug {
  const MedicationRecordDrug({
    required this.itemSeq,
    required this.method,
    required this.startDate,
    this.endDate,
    this.oneDose,
    this.dailyDoses,
    this.drug,
  });

  final String itemSeq;
  final ConfirmMethod method;
  final DateTime startDate;

  /// 그날 포함. null이면 계속 먹는 것으로 본다.
  final DateTime? endDate;

  /// 처방과 같은 형식(「1」, 「0.5」). 모르면 null.
  final String? oneDose;
  final String? dailyDoses;

  /// 약 정보(이름, 사진, 형태). 카탈로그에서 빠진 약이면 null.
  final CandidateDrug? drug;
}

/// 병용금기이거나 성분이 같은 상대 약이 있는 곳(상세 응답 `source`, 서버 #108, #111).
enum WarningSource {
  /// 같은 기록에 같이 찍힌 약.
  sameRecord('SAME_RECORD'),

  /// 다른 복용 기록의 약. 복용 기간이 겹칠 때만 온다.
  medicationRecord('MEDICATION_RECORD'),

  /// 저장된 처방의 약. 복용 기간이 겹칠 때만 온다.
  prescription('PRESCRIPTION'),

  /// 앱이 모르는 값. 걸린 약을 숨기면 안 되므로 버리지 않고 출처만 비워 보인다.
  unknown('');

  const WarningSource(this.wire);

  final String wire;

  static WarningSource fromWire(String? wire) =>
      values.firstWhere((value) => value.wire == wire, orElse: () => unknown);
}

/// 기록의 약과 병용금기로 등록됐거나 성분이 같은 상대 약 하나.
class RelatedDrug {
  const RelatedDrug({required this.itemSeq, required this.source, this.name});

  final String itemSeq;
  final WarningSource source;

  /// 카탈로그에서 빠진 약이면 null.
  final String? name;
}

/// 기록의 약 하나에 걸린 상대 약.
class DrugWarnings {
  const DrugWarnings({
    this.combinations = const [],
    this.duplicates = const [],
  });

  /// 병용금기로 등록된 약(서버 #108).
  final List<RelatedDrug> combinations;

  /// 성분이 하나라도 같은 다른 약(서버 #111, #115). 같은 약을 다시 기록한 것은 오지 않는다.
  final List<RelatedDrug> duplicates;
}

/// 복용 기간을 몰라 대조하지 못한 처방 약(서버 #111). 이 기록의 약과 관계있는 것만 온다.
/// 기간이 겹치는지 모르므로 경고가 아니라 「확인하지 못한 약」이다.
class UncheckedDrug {
  const UncheckedDrug({
    required this.itemSeq,
    this.name,
    this.combinationWith = const [],
    this.duplicateWith = const [],
  });

  final String itemSeq;

  /// 카탈로그에서 빠진 약이면 null.
  final String? name;

  /// 병용금기로 등록된 이 기록의 약(itemSeq).
  final List<String> combinationWith;

  /// 성분이 같은 이 기록의 약(itemSeq).
  final List<String> duplicateWith;
}

/// 기록 상세의 확인 결과.
class RecordWarnings {
  const RecordWarnings({this.byDrug = const {}, this.unchecked = const []});

  /// 기록의 약(itemSeq)마다 걸린 상대 약.
  final Map<String, DrugWarnings> byDrug;
  final List<UncheckedDrug> unchecked;
}

/// 복용 기록 한 건(저장 한 번).
class MedicationRecord {
  const MedicationRecord({
    required this.id,
    required this.takenAt,
    required this.drugs,
    this.title,
  });

  final String id;

  /// 알약을 찍어 확인한 시각.
  final DateTime takenAt;
  final List<MedicationRecordDrug> drugs;

  /// 사용자가 바꾼 제목(2-2-a, 서버 #105). 없으면 화면이 확인 시각으로 이름을 붙인다.
  final String? title;

  /// 제목만 바꾼 사본. null이면 제목을 지운다.
  MedicationRecord withTitle(String? title) =>
      MedicationRecord(id: id, takenAt: takenAt, drugs: drugs, title: title);
}
