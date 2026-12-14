import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../prescription/presentation/prescription_providers.dart';
import '../../records/presentation/record_providers.dart';
import '../domain/home_models.dart';

/// 홈 최근 확인 기록(1-d)에 보이는 기록 수. 나머지는 확인 기록 탭에서 본다.
const homeRecordLimit = 5;

/// 처방 카드는 서버에 저장된 처방 목록, 최근 확인 기록은 복용 기록 목록(#103). 둘 다 최신순.
/// 실패하면 자동으로 다시 부르지 않고 홈의 「다시 시도」를 기다린다.
final homeDataProvider = FutureProvider<HomeData>((ref) async {
  final (prescriptions, records) = await (
    ref.watch(prescriptionsProvider.future),
    ref.watch(medicationRecordsProvider.future),
  ).wait;
  return HomeData(
    prescriptions: prescriptions.map(HomePrescription.from).toList(),
    records: records.take(homeRecordLimit).toList(),
  );
}, retry: (retryCount, error) => null);
