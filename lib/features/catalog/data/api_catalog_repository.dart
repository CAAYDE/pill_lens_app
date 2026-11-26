import '../../../core/network/api_client.dart';
import '../domain/catalog_models.dart';
import '../domain/catalog_repository.dart';

class ApiCatalogRepository implements CatalogRepository {
  ApiCatalogRepository(this._client);

  final ApiClient _client;

  @override
  Future<CatalogDrug> fetchDrug(String itemSeq) => _client.get(
    '/api/catalog/${Uri.encodeComponent(itemSeq)}',
    decode: (data) => catalogDrugFromJson(data! as Map<String, dynamic>),
  );

  @override
  Future<List<CatalogSearchItem>> search(String name, {int size = 20}) =>
      _client.get(
        '/api/catalog/search',
        query: {'name': name, 'size': size},
        decode: (data) => [
          for (final item in data as List<dynamic>? ?? const [])
            catalogSearchItemFromJson(item as Map<String, dynamic>),
        ],
      );
}

/// 검색 결과 1건. 약품명은 식약처 원문 그대로 둔다(#71).
CatalogSearchItem catalogSearchItemFromJson(Map<String, dynamic> json) =>
    CatalogSearchItem(
      itemSeq: json['itemSeq'] as String,
      name: json['itemName'] as String,
      company: _text(json['entpName']),
      formLabel: _text(json['formLabel']),
      saleStatus: SaleStatus.fromWire(json['saleStatus'] as String?),
      pill: json['pill'] as bool? ?? false,
      ingredients: [
        for (final item in json['ingredients'] as List<dynamic>? ?? const [])
          ?_text(item),
      ],
    );

/// 약 상세 응답을 앱 모델로 바꾼다. DUR 문구는 고치지 않는다.
CatalogDrug catalogDrugFromJson(Map<String, dynamic> json) => CatalogDrug(
  itemSeq: json['itemSeq'] as String,
  name: json['itemName'] as String,
  company: _text(json['entpName']),
  etcOtc: _text(json['etcOtc']),
  className: _text(json['className']),
  imageUrl: _text(json['imageUrl']),
  saleStatusLabel: _text(json['saleStatusLabel']),
  saleStatusNormal: (json['saleStatus'] as String? ?? 'NORMAL') == 'NORMAL',
  ingredients: [
    for (final item in json['ingredients'] as List<dynamic>? ?? const [])
      DrugIngredient(
        name: (item as Map<String, dynamic>)['name'] as String,
        amount: _text(item['amount']),
        unit: _text(item['unit']),
      ),
  ],
  dur: [
    for (final item in json['dur'] as List<dynamic>? ?? const [])
      _durFromJson(item as Map<String, dynamic>),
  ],
);

DurInfo _durFromJson(Map<String, dynamic> json) => DurInfo(
  type: DurType.fromWire(json['type'] as String?),
  title: json['title'] as String,
  detail: _text(json['detail']),
  partners: [
    for (final item in json['partners'] as List<dynamic>? ?? const [])
      DurPartner(
        ingredient: (item as Map<String, dynamic>)['ingredient'] as String,
        reason: _text(item['reason']),
      ),
  ],
);

String? _text(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}
