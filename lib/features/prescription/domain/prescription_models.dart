/// 처방을 어떻게 등록했는지. 카드의 제목, 배지, 날짜 문구가 달라진다.
enum PrescriptionSource {
  easyAuth('간편인증'),
  photo('처방전 촬영'),
  manual('직접 입력');

  const PrescriptionSource(this.label);

  final String label;
}

/// 처방 하나(1-2 목록 카드, 1-2-C 처방 상세).
class Prescription {
  const Prescription({
    required this.id,
    required this.source,
    required this.date,
    required this.drugs,
    this.pharmacyName,
    this.clinicName,
  });

  final String id;
  final PrescriptionSource source;

  /// 간편인증은 조제일, 촬영은 사진에서 고른 날짜, 직접 입력은 등록일.
  final DateTime? date;
  final List<PrescribedDrug> drugs;

  /// 간편인증만 있다. 촬영과 직접 입력은 없을 수 있다.
  final String? pharmacyName;
  final String? clinicName;

  /// 「희남약국, 헥토의원」. 둘 다 없으면 null.
  String? get placeLine {
    final names = [pharmacyName, clinicName].whereType<String>();
    return names.isEmpty ? null : names.join(', ');
  }

  bool get hasPrescribedDate => source != PrescriptionSource.manual;
}

/// 처방 약 한 줄(1-2-A 약품 상세의 원본).
class PrescribedDrug {
  const PrescribedDrug({
    required this.name,
    this.effect,
    this.dosePerTime,
    this.timesPerDay,
    this.days,
    this.ingredients,
    this.content,
    this.formula,
    this.drugCode,
    this.atcCode,
    this.itemSeq,
  });

  final String name;

  /// 카탈로그 품목기준코드. 있으면 약 상세 API(/api/catalog/{itemSeq})로 효능과 DUR을 가져올 수 있다.
  final String? itemSeq;

  /// 「해열, 진통」 같은 효능 요약.
  final String? effect;

  /// 「1정」, 「0.5정」.
  final String? dosePerTime;
  final int? timesPerDay;
  final int? days;

  /// 「아세트아미노펜 500mg」.
  final String? ingredients;

  final String? content;
  final String? formula;
  final String? drugCode;
  final String? atcCode;

  /// 「1회 1정, 하루 3회, 3일」. 직접 입력처럼 복용 정보가 없으면 null.
  String? get doseLine {
    final parts = [
      if (dosePerTime != null) '1회 $dosePerTime',
      if (timesPerDay != null) '하루 $timesPerDay회',
      if (days != null) '$days일',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }
}

/// 최신 날짜부터 정렬하며, 날짜 정보가 없는 항목은 마지막에 둔다.
int comparePrescriptionDates(DateTime? a, DateTime? b) {
  if (a == null) return b == null ? 0 : 1;
  if (b == null) return -1;
  return b.compareTo(a);
}
