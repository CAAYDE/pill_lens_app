import '../../../core/network/api_client.dart';
import '../domain/prescription_import.dart';
import '../domain/prescription_models.dart';

class ApiPrescriptionImportRepository implements PrescriptionImportRepository {
  ApiPrescriptionImportRepository(this._client);

  final ApiClient _client;

  /// 1차 요청. 서버가 CODEF 응답을 기다려 수십 초 걸릴 수 있다(백엔드 권장 60초 이상).
  static const _startTimeout = Duration(seconds: 75);

  /// 완료 요청. 서버가 CODEF 응답을 최대 310초까지 기다리므로 그보다 길게 둔다(#93).
  /// 앱이 먼저 포기하면 재호출이 서버에서 처리 중인 요청과 겹친다.
  static const _completeTimeout = Duration(seconds: 330);

  @override
  Future<EasyAuthStarted> start({
    required EasyAuthApp app,
    required String userName,
    required String identity,
    required String phoneNumber,
  }) => _client.post(
    '/api/prescriptions/import',
    body: {
      'authApp': app.wire,
      'userName': userName,
      'identity': identity,
      'phoneNumber': phoneNumber,
    },
    receiveTimeout: _startTimeout,
    decode: (data) {
      final json = data! as Map<String, dynamic>;
      return EasyAuthStarted(
        importId: json['importId'] as String,
        expiresInSeconds: (json['expiresInSeconds'] as num).toInt(),
      );
    },
  );

  @override
  Future<List<Prescription>> complete({
    required String importId,
    required String identity,
  }) => _client.post(
    '/api/prescriptions/import/$importId/complete',
    body: {'identity': identity},
    receiveTimeout: _completeTimeout,
    decode: (data) {
      final items = data! as List<dynamic>;
      return [
        for (final (index, item) in items.indexed)
          importedPrescriptionFromJson(
            item as Map<String, dynamic>,
            id: 'import-$importId-$index',
          ),
      ];
    },
  );
}

/// 불러오기 응답 한 건을 앱 모델로 바꾼다.
Prescription importedPrescriptionFromJson(
  Map<String, dynamic> json, {
  required String id,
}) {
  final date = DateTime.tryParse(json['dispensedDate'] as String? ?? '');
  return Prescription(
    id: id,
    source: PrescriptionSource.easyAuth,
    date: date,
    pharmacyName: _text(json['pharmacy']),
    clinicName: _text(json['prescriber']),
    drugs: [
      for (final drug in json['drugs'] as List<dynamic>? ?? const [])
        _drugFromJson(drug as Map<String, dynamic>),
    ],
  );
}

PrescribedDrug _drugFromJson(Map<String, dynamic> json) {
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
  );
}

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
