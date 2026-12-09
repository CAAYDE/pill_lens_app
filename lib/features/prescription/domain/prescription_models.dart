/// 처방을 어떻게 등록했는지. 카드의 제목, 배지, 날짜 문구가 달라진다.
/// [wire]는 처방 저장 API의 `source` 값(백엔드 #96).
enum PrescriptionSource {
  easyAuth('간편인증', 'EASY_AUTH'),
  photo('처방전 촬영', 'PHOTO'),
  manual('직접 입력', 'MANUAL');

  const PrescriptionSource(this.label, this.wire);

  final String label;
  final String wire;

  /// 모르는 값이면 null. 어떻게 다룰지는 부르는 쪽이 정한다.
  static PrescriptionSource? fromWire(String? wire) =>
      values.where((source) => source.wire == wire).firstOrNull;
}

/// 처방 하나(1-2 목록 카드, 1-2-C 처방 상세, 09 확인 카드).
class Prescription {
  const Prescription({
    required this.id,
    required this.source,
    required this.date,
    required this.drugs,
    this.pharmacyName,
    this.clinicName,
    this.dispensed,
    this.raw,
  });

  /// 서버에 저장된 처방은 서버 id(숫자)를 문자열로 바꾼 값.
  /// 09에서 확인 중인 처방은 앱이 붙인 임시 id(저장하면 서버 id로 바뀐다).
  final String id;
  final PrescriptionSource source;

  /// 화면에 보이는 날짜. 조제일이 있으면 조제일, 없으면 등록일.
  /// 간편인증인데 조제일이 없으면 null(「조제일 정보 없음」).
  final DateTime? date;
  final List<PrescribedDrug> drugs;

  /// 간편인증만 있다. 촬영과 직접 입력은 없을 수 있다.
  final String? pharmacyName;
  final String? clinicName;

  /// [date]가 조제일인지. null이면 등록 방식으로 정한다(간편인증만 조제일).
  /// 서버에서 읽은 처방은 `dispensedDate`가 있었는지로 채운다.
  final bool? dispensed;

  /// 간편인증 불러오기 응답의 처방 한 건 원본(`drugs`는 빼고 약마다 따로 둔다).
  /// 저장할 때 그대로 보낸다(백엔드 #99). 서버에서 읽은 처방과 직접 입력은 null.
  final Map<String, Object?>? raw;

  /// 「희남약국, 헥토의원」. 둘 다 없으면 null.
  String? get placeLine {
    final names = [pharmacyName, clinicName].whereType<String>();
    return names.isEmpty ? null : names.join(', ');
  }

  /// [date]가 조제일(처방일)이면 true, 등록일이면 false.
  bool get hasPrescribedDate =>
      dispensed ?? source == PrescriptionSource.easyAuth;

  /// 약 목록만 바꾼 사본(09-B 빼기). 약의 원본 값은 약과 함께 남거나 빠진다.
  Prescription withDrugs(List<PrescribedDrug> drugs) => Prescription(
    id: id,
    source: source,
    date: date,
    drugs: drugs,
    pharmacyName: pharmacyName,
    clinicName: clinicName,
    dispensed: dispensed,
    raw: raw,
  );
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
    this.raw,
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

  /// 간편인증 불러오기 응답의 약 한 개 원본. 화면용 값(「1정」 등)으로 바꾸기 전 값이라
  /// 저장할 때 이것을 그대로 보낸다(백엔드 #99). 09-B에서 약을 빼면 이 값도 같이 빠진다.
  /// 직접 입력한 약과 서버에서 읽은 약은 null.
  final Map<String, Object?>? raw;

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
