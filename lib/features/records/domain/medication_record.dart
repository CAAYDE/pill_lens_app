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
typedef RecordDrugInput = ({String itemSeq, ConfirmMethod method});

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

  /// 사용자가 바꾼 제목(2-2-a). 없으면 화면이 확인 시각으로 이름을 붙인다.
  /// 서버에 제목 필드가 아직 없어 지금은 늘 null이다.
  final String? title;

  MedicationRecord copyWith({String? title}) => MedicationRecord(
    id: id,
    takenAt: takenAt,
    drugs: drugs,
    title: title ?? this.title,
  );
}
