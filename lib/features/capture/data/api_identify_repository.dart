import 'package:dio/dio.dart';

import '../../../core/image/photo_normalizer.dart';
import '../../../core/network/api_client.dart';
import '../domain/identify_models.dart';
import '../domain/identify_repository.dart';

class ApiIdentifyRepository implements IdentifyRepository {
  ApiIdentifyRepository(this._client);

  final ApiClient _client;

  /// 서버 최악 약 15초(#89 「앱 타임아웃은 20초 이상」)에 여유를 둔다.
  static const _receiveTimeout = Duration(seconds: 30);

  /// 느린 모바일 망에서 5MB까지 올리는 시간.
  static const _sendTimeout = Duration(seconds: 60);

  /// 서버 제한.
  static const _maxCandidates = 500;

  @override
  Future<IdentifyResult> identify(
    NormalizedPhoto photo, {
    List<String> candidates = const [],
  }) {
    final seqs = candidates.toSet().take(_maxCandidates).toList();
    return _client.post(
      '/api/pills/identify',
      body: FormData.fromMap({
        'image': MultipartFile.fromBytes(
          photo.bytes,
          filename: 'pill.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
      }),
      query: seqs.isEmpty ? null : {'candidates': seqs.join(',')},
      receiveTimeout: _receiveTimeout,
      sendTimeout: _sendTimeout,
      decode: (data) => identifyResultFromJson(data! as Map<String, dynamic>),
    );
  }
}

IdentifyResult identifyResultFromJson(Map<String, dynamic> json) =>
    IdentifyResult(
      imageWidth: (json['imageWidth'] as num).toInt(),
      imageHeight: (json['imageHeight'] as num).toInt(),
      pills: [
        for (final item in json['pills'] as List<dynamic>? ?? const [])
          _pillFromJson(
            item as Map<String, dynamic>,
            identifyId: json['identifyId'] as String?,
          ),
      ]..sort((a, b) => a.index.compareTo(b.index)),
    );

DetectedPill _pillFromJson(
  Map<String, dynamic> json, {
  required String? identifyId,
}) {
  final box = json['box'] as Map<String, dynamic>;
  final index = (json['index'] as num).toInt();
  final verdict = IdentifyVerdict.fromWire(json['result'] as String?);
  final drugs = [
    for (final item in json['candidates'] as List<dynamic>? ?? const [])
      switch ((item as Map<String, dynamic>)['drug']) {
        final Map<String, dynamic> drug => candidateDrugFromJson(drug),
        _ => null,
      },
  ];
  return DetectedPill(
    index: index,
    box: PillBox(
      x1: (box['x1'] as num).toDouble(),
      y1: (box['y1'] as num).toDouble(),
      x2: (box['x2'] as num).toDouble(),
      y2: (box['y2'] as num).toDouble(),
    ),
    verdict: verdict,
    // 확정은 첫 번째 후보다. 그 약이 카탈로그에 없어 이름을 모르면(drug null) 뒤 후보를 확정처럼
    // 올리지 않고 모르는 약으로 둔다(안전 규칙 1).
    candidates:
        verdict == IdentifyVerdict.identified && drugs.firstOrNull == null
        ? const []
        : [...drugs.nonNulls],
    source: identifyId == null ? null : (identifyId: identifyId, index: index),
  );
}

/// 검색 결과 1건 형식의 약 정보. 식별 후보, 복용 기록 목록(#103)의 `drug`가 같은 형식이다.
CandidateDrug candidateDrugFromJson(Map<String, dynamic> json) => CandidateDrug(
  itemSeq: json['itemSeq'] as String,
  name: json['itemName'] as String,
  company: _text(json['entpName']),
  imageUrl: _text(json['imageUrl']),
  formLabel: _text(json['formLabel']),
  printFront: _text(json['printFront']),
  printBack: _text(json['printBack']),
  ingredients: [
    for (final item in json['ingredients'] as List<dynamic>? ?? const [])
      ?_text(item),
  ],
  saleStatusLabel: _text(json['saleStatusLabel']),
  saleStatusNormal: (json['saleStatus'] as String? ?? 'NORMAL') == 'NORMAL',
);

String? _text(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}
