import '../../../core/network/api_client.dart';
import '../../capture/data/api_identify_repository.dart';
import '../domain/medication_record.dart';
import '../domain/medication_record_repository.dart';

/// 복용 기록 저장, 목록, 상세(병용금기, 같은 성분), 제목 수정, 삭제 API
/// (🔒, 백엔드 #102, #103, #105, #108, #111, #112).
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

  // 나머지 값은 목록과 같아서 확인 결과만 읽는다.
  @override
  Future<RecordWarnings> fetchWarnings(String id) => _client.get(
    '$_path/${Uri.encodeComponent(id)}',
    decode: (data) => _warningsFromJson(data! as Map<String, dynamic>),
  );

  @override
  Future<String> saveRecord({
    required DateTime takenAt,
    required RecordInput input,
  }) => _client.post(
    _path,
    body: {
      'takenAt': localDateTimeWire(takenAt),
      'drugs': [
        for (final drug in input.drugs)
          {
            'itemSeq': drug.itemSeq,
            'method': drug.method.wire,
            'pillIndex': ?drug.pillIndex,
          },
      ],
      'identifyId': ?input.identifyId,
    },
    decode: (data) => '${(data! as Map<String, dynamic>)['id']}',
  );

  // null을 보내면 서버가 제목을 지운다(#105). 빈 문자열도 같지만 뜻이 분명하게 null로 보낸다.
  @override
  Future<void> renameRecord(String id, String? title) => _client.patch(
    '$_path/${Uri.encodeComponent(id)}',
    body: {'title': title},
    decode: (_) {},
  );

  @override
  Future<void> deleteRecord(String id) =>
      _client.delete('$_path/${Uri.encodeComponent(id)}', decode: (_) {});
}

/// 목록 응답의 기록 한 건.
MedicationRecord medicationRecordFromJson(Map<String, dynamic> json) =>
    MedicationRecord(
      id: '${json['id']}',
      takenAt: DateTime.parse(json['takenAt'] as String),
      // #105부터 내려옴. 저장 때는 늘 null이고, 비어 있으면 화면이 확인 시각을 보인다.
      title: switch (json['title']) {
        final String title when title.trim().isNotEmpty => title,
        _ => null,
      },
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

// 목록 필드가 없으면 빈 목록으로 채우지 않고 실패시킨다. 확인 못 한 것이 「없음」으로 보이면 안 된다.
RecordWarnings _warningsFromJson(Map<String, dynamic> json) => RecordWarnings(
  byDrug: {
    for (final drug
        in (json['drugs'] as List<dynamic>).cast<Map<String, dynamic>>())
      drug['itemSeq'] as String: DrugWarnings(
        combinations: _relatedFromJson(drug['combinationWarnings']),
        duplicates: _relatedFromJson(drug['duplicateWarnings']),
      ),
  },
  unchecked: [
    for (final item
        in (json['uncheckedDrugs'] as List<dynamic>)
            .cast<Map<String, dynamic>>())
      UncheckedDrug(
        itemSeq: item['itemSeq'] as String,
        name: item['itemName'] as String?,
        combinationWith: (item['combinationWith'] as List<dynamic>).cast(),
        duplicateWith: (item['duplicateWith'] as List<dynamic>).cast(),
      ),
  ],
);

List<RelatedDrug> _relatedFromJson(Object? json) => [
  for (final item in (json! as List<dynamic>).cast<Map<String, dynamic>>())
    RelatedDrug(
      itemSeq: item['itemSeq'] as String,
      name: item['itemName'] as String?,
      source: WarningSource.fromWire(item['source'] as String?),
    ),
];

/// 서버 LocalDateTime 형식(한국 시간, 초까지) 「2026-12-03T10:59:00」.
String localDateTimeWire(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}-${two(time.month)}-'
      '${two(time.day)}T${two(time.hour)}:${two(time.minute)}:'
      '${two(time.second)}';
}
