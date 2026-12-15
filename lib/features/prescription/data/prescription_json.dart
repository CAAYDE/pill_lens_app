// 처방 불러오기 응답, 처방 저장 요청, 저장된 처방 응답과 앱 모델 사이의 변환.
// 키는 백엔드 ImportedPrescription, PrescriptionSaveRequest, SavedPrescription(#96, #98)과 같다.
import '../domain/prescription_models.dart';

/// 불러오기 완료 응답의 처방 한 건을 앱 모델로 바꾼다.
/// 화면용 값과 함께 원본을 처방과 약마다 들고 있다가 저장할 때 그대로 보낸다(#99).
///
/// 원본은 버리지 않는다. 화면용 값(「1정」)에서 요청을 다시 만들면 `drugCode`(보험코드),
/// `content` 같은 값이 빠진다. 서버는 보험코드 → itemSeq → 약품명 순서로 카탈로그 약을 찾는다.
/// 보험코드가 빠지면 1순위가 사라지고 이름으로만 찾게 되어 연결이 틀어진다.
Prescription importedPrescriptionFromJson(
  Map<String, dynamic> json, {
  required String id,
}) {
  return Prescription(
    id: id,
    source: PrescriptionSource.easyAuth,
    date: _date(json['dispensedDate']),
    pharmacyName: _text(json['pharmacy']),
    clinicName: _text(json['prescriber']),
    raw: Map.unmodifiable({
      for (final MapEntry(:key, :value) in json.entries)
        if (key != 'drugs') key: value,
    }),
    drugs: [
      for (final drug in json['drugs'] as List<dynamic>? ?? const [])
        _drugFromJson(drug as Map<String, dynamic>, keepRaw: true),
    ],
  );
}

/// 처방 저장, 목록, 상세 응답의 처방 한 건을 앱 모델로 바꾼다.
/// 불러오기 응답과 다른 점: id는 숫자를 문자열로, source는 응답 값,
/// 날짜는 조제일이 없으면 등록일(#99).
Prescription savedPrescriptionFromJson(Map<String, dynamic> json) {
  // 앱이 모르는 등록 방식이 새로 생겨도 목록이 깨지지 않게 직접 입력처럼 보인다.
  // 처방 하나 때문에 목록 전체가 에러가 되면 홈, 처방 내역, 식별 후보가 다 같이 멈춘다.
  final source =
      PrescriptionSource.fromWire(json['source'] as String?) ??
      PrescriptionSource.manual;
  final dispensedDate = _date(json['dispensedDate']);
  final easyAuth = source == PrescriptionSource.easyAuth;
  return Prescription(
    id: '${json['id']}',
    source: source,
    // 조제일을 모르는 간편인증 처방은 서버도 맨 뒤로 정렬한다. 등록일을 조제일처럼 보이지 않게 비워 둔다.
    date: dispensedDate ?? (easyAuth ? null : _date(json['registeredAt'])),
    dispensed: dispensedDate != null || easyAuth,
    pharmacyName: _text(json['pharmacy']),
    clinicName: _text(json['prescriber']),
    drugs: [
      for (final drug in json['drugs'] as List<dynamic>? ?? const [])
        _drugFromJson(drug as Map<String, dynamic>, keepRaw: false),
    ],
  );
}

/// `POST /api/prescriptions`의 처방 한 건.
///
/// 간편인증으로 불러온 처방은 불러오기 응답 원본에 `source`만 붙여 보낸다. 09-B에서 뺀 약은
/// [Prescription.drugs]에 없으니 원본도 같이 빠진다. `matchedBy`, `pill` 같은 값도 그대로 가지만
/// 서버가 무시하고 다시 계산한다.
///
/// 앱은 보낼 키를 골라내지 않는다. 골라내기 시작하면 서버가 키를 하나 늘릴 때마다 앱도 같이
/// 고쳐야 하고, 빠뜨리면 아무 에러 없이 값이 사라진다. 어떤 키를 쓸지는 받는 서버가 정한다.
///
/// 원본이 없는 약(직접 입력)은 `name`과 `itemSeq`만 보낸다(검색 응답의 `itemName`이 [PrescribedDrug.name]).
/// 촬영은 약품명과 사용자가 확인한 약효·투약 정보만 보낸다.
Map<String, Object?> prescriptionSaveJson(Prescription prescription) {
  final raw = prescription.raw;
  final date = prescription.date;
  return {
    if (raw != null)
      ...raw
    else ...{
      if (prescription.hasPrescribedDate && date != null)
        'dispensedDate': _wireDate(date),
      if (prescription.pharmacyName != null)
        'pharmacy': prescription.pharmacyName,
      if (prescription.clinicName != null)
        'prescriber': prescription.clinicName,
    },
    'source': prescription.source.wire,
    'drugs': [
      for (final drug in prescription.drugs)
        if (prescription.source == PrescriptionSource.photo)
          {
            'name': drug.name,
            if (drug.effect != null) 'effect': drug.effect,
            if (drug.dosePerTime != null) 'oneDose': drug.dosePerTime,
            if (drug.timesPerDay != null)
              'dailyDoses': drug.timesPerDay.toString(),
            if (drug.days != null) 'totalDosingDays': drug.days.toString(),
          }
        else if (drug.raw case final raw?)
          raw
        else
          {
            'name': drug.name,
            if (drug.itemSeq != null) 'itemSeq': drug.itemSeq,
          },
    ],
  };
}

PrescribedDrug _drugFromJson(
  Map<String, dynamic> json, {
  required bool keepRaw,
}) {
  final oneDose = _number(json['oneDose']);
  return PrescribedDrug(
    name: json['name'] as String,
    effect: _text(json['effect']),
    // 함량 칸에 「1정」처럼 단위가 와서 1회 투약량 뒤에 그 단위를 붙인다.
    dosePerTime: oneDose == null
        ? null
        : '$oneDose${_unit(_text(json['content']))}',
    timesPerDay: int.tryParse(_number(json['dailyDoses']) ?? ''),
    days: int.tryParse(_number(json['totalDosingDays']) ?? ''),
    ingredients: _text(json['ingredients']),
    itemSeq: _text(json['itemSeq']),
    raw: keepRaw ? Map.unmodifiable(json) : null,
  );
}

/// 「2026-09-30」, 「2026-11-30T21:10:00」. 비었거나 읽을 수 없으면 null.
DateTime? _date(Object? value) => DateTime.tryParse(value as String? ?? '');

/// 서버 LocalDate 형식 「2026-09-30」.
String _wireDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String? _text(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

/// 「1.00」은 「1」로, 「0.50」은 「0.5」로.
String? _number(Object? value) {
  final text = _text(value);
  if (text == null) return null;
  final number = num.tryParse(text);
  if (number == null) return text;
  return number == number.truncate()
      ? number.truncate().toString()
      : number.toString();
}

/// 「9mL/포」는 「포」, 「1정」은 「정」. 숫자만 있거나 비어 있으면 단위 없음.
String _unit(String? content) =>
    content?.split('/').last.replaceAll(RegExp(r'[\d.\s]'), '') ?? '';
