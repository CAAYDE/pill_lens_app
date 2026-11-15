import 'catalog_models.dart';

/// 약 카탈로그(식약처 낱알식별, 허가정보, DUR). 실패하면 ApiException을 던진다.
abstract interface class CatalogRepository {
  /// 없는 품목기준코드면 CATALOG_NOT_FOUND.
  Future<CatalogDrug> fetchDrug(String itemSeq);
}
