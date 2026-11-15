import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/api_catalog_repository.dart';
import '../domain/catalog_models.dart';
import '../domain/catalog_repository.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => ApiCatalogRepository(ref.watch(apiClientProvider)),
);

/// 품목기준코드로 약 상세와 DUR을 가져온다.
final catalogDrugProvider = FutureProvider.family<CatalogDrug, String>(
  (ref, itemSeq) => ref.watch(catalogRepositoryProvider).fetchDrug(itemSeq),
);
