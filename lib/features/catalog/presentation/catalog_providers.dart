import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/api_catalog_repository.dart';
import '../data/api_combination_repository.dart';
import '../domain/catalog_models.dart';
import '../domain/catalog_repository.dart';
import '../domain/combination_repository.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => ApiCatalogRepository(ref.watch(apiClientProvider)),
);

/// 품목기준코드로 약 상세와 DUR을 가져온다.
final catalogDrugProvider = FutureProvider.family<CatalogDrug, String>(
  (ref, itemSeq) => ref.watch(catalogRepositoryProvider).fetchDrug(itemSeq),
);

/// 약품명 검색(05-C). 입력이 바뀔 때마다 새로 부르고, 화면을 떠나면 버린다.
/// 실패하면 자동으로 다시 부르지 않고 화면의 「다시 시도」를 기다린다.
final catalogSearchProvider = FutureProvider.autoDispose
    .family<List<CatalogSearchItem>, String>(
      (ref, name) => ref.watch(catalogRepositoryProvider).search(name),
      retry: (retryCount, error) => null,
    );

/// 병용금기 대조. 같이 찍힌 약 확인(capture/same_shot_check.dart)이 쓴다.
final combinationRepositoryProvider = Provider<CombinationRepository>(
  (ref) => ApiCombinationRepository(ref.watch(apiClientProvider)),
);
