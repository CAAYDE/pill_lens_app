// 알약 식별 API(`POST /api/pills/identify`, 백엔드 #89) 응답 중 화면에 쓰는 것.

/// 서버 판정(`pills[].result`). 모르는 값은 [retake]로 받는다(#89 「모르는 result는 RETAKE처럼」).
enum IdentifyVerdict {
  identified('IDENTIFIED'),
  multiCandidate('MULTI_CANDIDATE'),
  notInPrescription('NOT_IN_PRESCRIPTION'),
  retake('RETAKE');

  const IdentifyVerdict(this.wire);

  final String wire;

  static IdentifyVerdict fromWire(String? wire) =>
      values.firstWhere((value) => value.wire == wire, orElse: () => retake);
}

/// 화면에서 쓰는 세 가지 상태(「찾았어요」, 「후보 확인」, 「모르는 약」).
enum PillStatus {
  found('찾았어요'),
  candidates('후보 확인'),
  unknown('모르는 약');

  const PillStatus(this.label);

  final String label;
}

/// 사진 속 알약 위치. 보낸 JPEG 픽셀 기준(회전은 앱이 이미 적용해서 보냄).
class PillBox {
  const PillBox({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  double get width => x2 - x1;
  double get height => y2 - y1;
}

/// 후보 약 하나. 검색 결과 1건과 같은 형식(`CatalogSearchItem`) 중 쓰는 것만.
class CandidateDrug {
  const CandidateDrug({
    required this.itemSeq,
    required this.name,
    this.company,
    this.imageUrl,
    this.formLabel,
    this.printFront,
    this.printBack,
    this.ingredients = const [],
    this.saleStatusLabel,
    this.saleStatusNormal = true,
  });

  final String itemSeq;
  final String name;
  final String? company;
  final String? imageUrl;

  /// 「정제」, 「경질캡슐」.
  final String? formLabel;
  final String? printFront;
  final String? printBack;

  /// 성분명만(함량 없음).
  final List<String> ingredients;
  final String? saleStatusLabel;
  final bool saleStatusNormal;

  /// 「각인 ABC / 10」. 각인이 없으면 null.
  String? get printLine {
    final prints = [printFront, printBack].nonNulls;
    return prints.isEmpty ? null : '각인 ${prints.join(' / ')}';
  }
}

/// 서버가 보관한 식별(`identifyId`)과 그 응답 안의 알약 번호(`pills[].index`). 기록 저장 때 같이 보내
/// 사용자가 확인한 약을 사진 속 그 알약에 붙인다(학습용, 서버 #112).
typedef PillSource = ({String identifyId, int index});

/// 사진에서 찾은 알약 하나.
class DetectedPill {
  const DetectedPill({
    required this.index,
    required this.box,
    required this.verdict,
    this.candidates = const [],
    this.source,
  });

  /// 서버가 붙인 번호(0부터). 화면 번호는 목록 순서로 따로 매긴다.
  final int index;
  final PillBox box;
  final IdentifyVerdict verdict;

  /// 처방 안의 후보, 닮은 순. 카탈로그에 없는 후보(drug null)는 이미 뺐다.
  /// `outsideCandidates`(처방 밖 후보)는 받지 않는다. 처방 밖 약은 처방 없이 다시 식별해서
  /// AI 판정을 받는다(identify_with_fallback.dart, 12/9).
  final List<CandidateDrug> candidates;

  /// 이 판정이 나온 식별. 처방 없이 다시 식별한 알약은 [index]와 번호가 다를 수 있다.
  /// 서버가 사진을 보관하지 못했으면 null.
  final PillSource? source;

  /// 안전 규칙 1, 3: 확정은 후보가 실제로 있을 때만, 다후보는 하나로 단정하지 않는다.
  PillStatus get status => switch (verdict) {
    IdentifyVerdict.identified when candidates.isNotEmpty => PillStatus.found,
    IdentifyVerdict.multiCandidate when candidates.isNotEmpty =>
      PillStatus.candidates,
    _ => PillStatus.unknown,
  };

  /// 확정된 약. [status]가 found일 때만 있다.
  CandidateDrug? get identifiedDrug =>
      status == PillStatus.found ? candidates.first : null;
}

/// 사진 한 장의 식별 결과.
class IdentifyResult {
  const IdentifyResult({
    required this.imageWidth,
    required this.imageHeight,
    required this.pills,
  });

  final int imageWidth;
  final int imageHeight;
  final List<DetectedPill> pills;
}
