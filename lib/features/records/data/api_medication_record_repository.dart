import '../../../core/network/api_client.dart';
import '../../capture/data/api_identify_repository.dart';
import '../domain/medication_record.dart';
import '../domain/medication_record_repository.dart';

/// 복용 기록 저장, 목록 API(🔒, 백엔드 #102, #103).
class ApiMedicationRecordRepository implements MedicationRecordRepository {
  ApiMedicationRecordRepository(this._client);

  final ApiClient _client;

  static const _path = '/api/medication-records';

  @override
  Future<List<MedicationRecord>> fetchRecords() => _client.get(
    _path,
    decode: (data) => [
      for (final item in data! as List<dynamic>)
        medicationRecordFromJson(item as Map<String, dynamic>),
    ],
  );

  @override
  Future<String> saveRecord({
    required DateTime takenAt,
    required List<RecordDrugInput> drugs,
  }) => _client.post(
    _path,
    body: {
      'takenAt': localDateTimeWire(takenAt),
      'drugs': [
        for (final drug in drugs)
          {'itemSeq': drug.itemSeq, 'method': drug.method.wire},
      ],
    },
    decode: (data) => '${(data! as Map<String, dynamic>)['id']}',
  );
}

/// 목록 응답의 기록 한 건.
MedicationRecord medicationRecordFromJson(Map<String, dynamic> json) =>
    MedicationRecord(
      id: '${json['id']}',
      takenAt: DateTime.parse(json['takenAt'] as String),
      drugs: [
        for (final item in json['drugs'] as List<dynamic>? ?? const [])
          _drugFromJson(item as Map<String, dynamic>),
      ],
    );

MedicationRecordDrug _drugFromJson(Map<String, dynamic> json) =>
    MedicationRecordDrug(
      itemSeq: json['itemSeq'] as String,
      method: ConfirmMethod.fromWire(json['method'] as String?),
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.tryParse(json['endDate'] as String? ?? ''),
      oneDose: json['oneDose'] as String?,
      dailyDoses: json['dailyDoses'] as String?,
      drug: switch (json['drug']) {
        final Map<String, dynamic> drug => candidateDrugFromJson(drug),
        _ => null,
      },
    );

/// 서버 LocalDateTime 형식(한국 시간, 초까지) 「2026-12-03T10:59:00」.
String localDateTimeWire(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}-${two(time.month)}-'
      '${two(time.day)}T${two(time.hour)}:${two(time.minute)}:'
      '${two(time.second)}';
}
