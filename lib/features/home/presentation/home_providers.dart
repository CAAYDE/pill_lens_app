import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../prescription/presentation/prescription_providers.dart';
import '../data/fake_home_repository.dart';
import '../domain/home_models.dart';
import '../domain/home_repository.dart';

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => FakeHomeRepository(),
);

/// 처방 카드는 서버에 저장된 처방 목록(최신순), 최근 확인 기록은 아직 Fake.
/// 실패하면 자동으로 다시 부르지 않고 홈의 「다시 시도」를 기다린다.
final homeDataProvider = FutureProvider<HomeData>((ref) async {
  final prescriptions = await ref.watch(prescriptionsProvider.future);
  final records = await ref.watch(homeRepositoryProvider).fetchRecords();
  return HomeData(
    prescriptions: prescriptions.map(HomePrescription.from).toList(),
    records: records,
  );
}, retry: (retryCount, error) => null);
