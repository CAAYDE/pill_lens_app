/// DUR 종류. 서버가 새 종류를 보내면 [other]로 받는다.
enum DurType {
  combination('COMBINATION'),
  pregnancy('PREGNANCY'),
  age('AGE'),
  elderly('ELDERLY'),
  other('');

  const DurType(this.wire);

  final String wire;

  static DurType fromWire(String? wire) =>
      values.firstWhere((type) => type.wire == wire, orElse: () => other);
}

/// 병용금기 상대 성분과 사유.
class DurPartner {
  const DurPartner({required this.ingredient, this.reason});

  final String ingredient;
  final String? reason;
}

/// DUR 종류 하나(1-1-3 버튼 하나, 1-1-3-1 팝업 하나). 문구는 서버(식약처 원문)를 바꾸지 않고 보인다.
class DurInfo {
  const DurInfo({
    required this.type,
    required this.title,
    this.detail,
    this.partners = const [],
  });

  final DurType type;

  /// 「임부금기 2등급」, 「병용금기 2개」.
  final String title;

  /// 상세 문구 원문. 병용금기는 null이고 [partners]를 쓴다.
  final String? detail;
  final List<DurPartner> partners;
}

class DrugIngredient {
  const DrugIngredient({required this.name, this.amount, this.unit});

  final String name;
  final String? amount;
  final String? unit;

  /// 「500mg」. 함량이 없으면 null.
  String? get strength {
    if (amount == null) return null;
    return '${_trimZeros(amount!)}${_shortUnit(unit)}';
  }

  /// 식약처 원문은 업체마다 「650.00」, 「300.0」, 「12.5」처럼 표기가 달라 소수점 뒤 끝자리 0만 뗀다.
  /// 반올림은 하지 않아 값은 바뀌지 않는다(「12.50」→「12.5」, 「0.25」 그대로). 숫자가 아니면 그대로.
  static String _trimZeros(String amount) {
    final match = RegExp(r'^(\d+)\.(\d*?)0+$').firstMatch(amount);
    if (match == null) return amount;
    final fraction = match.group(2)!;
    return fraction.isEmpty ? match.group(1)! : '${match.group(1)}.$fraction';
  }

  /// 「아세트아미노펜 500mg」.
  String get label => [name, ?strength].join(' ');

  static String _shortUnit(String? unit) => switch (unit) {
    null => '',
    '밀리그램' => 'mg',
    '마이크로그램' => 'µg',
    '그램' => 'g',
    '밀리리터' => 'mL',
    _ => unit,
  };
}

/// 약 상세(1-1-3). 카탈로그 API `GET /api/catalog/{itemSeq}` 응답 중 화면에 쓰는 것만 둔다.
class CatalogDrug {
  const CatalogDrug({
    required this.itemSeq,
    required this.name,
    this.company,
    this.etcOtc,
    this.className,
    this.imageUrl,
    this.saleStatusLabel,
    this.saleStatusNormal = true,
    this.ingredients = const [],
    this.dur = const [],
  });

  final String itemSeq;
  final String name;

  /// 제조사.
  final String? company;

  /// 「전문의약품」, 「일반의약품」.
  final String? etcOtc;

  /// 효능 분류(「해열.진통.소염제」).
  final String? className;
  final String? imageUrl;
  final String? saleStatusLabel;

  /// 판매 중이 아니면(수출용, 취하 등) 태그로 알린다(11/9, 표시만).
  final bool saleStatusNormal;
  final List<DrugIngredient> ingredients;

  /// 비어 있으면 「등록된 DUR 주의사항이 없습니다」(안전 규칙 5, 「안전」으로 읽히지 않게).
  final List<DurInfo> dur;

  /// 이름 아래 한 줄. 성분이 하나면 함량만, 둘이면 함께, 그보다 많으면 개수만.
  String? get strengthLine {
    final strengths = ingredients.map((item) => item.strength).nonNulls;
    if (strengths.isEmpty) return null;
    if (ingredients.length > 2) return '성분 ${ingredients.length}개';
    return strengths.join(', ');
  }
}

/// 판매 상태(#38, #48, #79). 서버가 새 값을 보내면 [unknown]으로 받는다.
enum SaleStatus {
  normal('NORMAL'),
  expired('EXPIRED'),
  exportOnly('EXPORT_ONLY'),
  discontinued('DISCONTINUED'),
  withdrawn('WITHDRAWN'),
  cancelled('CANCELLED'),
  unknown('UNKNOWN');

  const SaleStatus(this.wire);

  final String wire;

  static SaleStatus fromWire(String? wire) => wire == null
      ? normal
      : values.firstWhere((value) => value.wire == wire, orElse: () => unknown);

  /// 화면 태그. 「판매 중」은 보이지 않고, 팔지 않는 네 가지는 「판매 중단」 하나로 묶는다
  /// (#79 지호, 서우님 의견: NORMAL 생략, 화면에서 묶기).
  String? get tagLabel => switch (this) {
    normal => null,
    exportOnly => '수출용',
    unknown => '허가 정보 없음',
    expired || discontinued || withdrawn || cancelled => '판매 중단',
  };
}

/// 약품명 검색 결과 1건(05-C). 함량을 이름에서 떼지 않는다(#71).
class CatalogSearchItem {
  const CatalogSearchItem({
    required this.itemSeq,
    required this.name,
    this.company,
    this.formLabel,
    this.saleStatus = SaleStatus.normal,
    this.pill = false,
    this.ingredients = const [],
  });

  final String itemSeq;

  /// 식약처 원문(「타이레놀정500밀리그람(아세트아미노펜)」).
  final String name;

  /// 업체명. 이름이 같은 약을 가르는 데 필요해서 카드에 보인다(#71).
  final String? company;

  /// 형태 태그(「정제」, 「시럽·물약」). 서버 문구를 그대로 쓴다(#79).
  final String? formLabel;
  final SaleStatus saleStatus;
  final bool pill;

  /// 성분명만(함량 없음).
  final List<String> ingredients;
}
