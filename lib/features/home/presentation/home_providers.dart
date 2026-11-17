import '../../prescription/domain/prescription_models.dart'
    show comparePrescriptionDates;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../prescription/data/fake_prescription_repository.dart';
import '../../prescription/presentation/easy_auth/easy_auth_flow.dart';
import '../../prescription/presentation/prescription_providers.dart';
import '../data/fake_home_repository.dart';
import '../domain/home_models.dart';
import '../domain/home_repository.dart';

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  final prescriptions = ref.watch(prescriptionRepositoryProvider);
  return FakeHomeRepository(
    prescriptions: prescriptions is FakePrescriptionRepository
        ? prescriptions
        : null,
  );
});

/// 간편인증으로 방금 불러온 처방도 처방 카드에 합친다(최신순).
final homeDataProvider = FutureProvider<HomeData>((ref) async {
  final imported = ref.watch(sessionPrescriptionsProvider);
  final data = await ref.watch(homeRepositoryProvider).fetchHome();
  if (imported.isEmpty) return data;
  final prescriptions = [
    ...imported.map(HomePrescription.from),
    ...data.prescriptions,
  ]..sort((a, b) => comparePrescriptionDates(a.date, b.date));
  return HomeData(prescriptions: prescriptions, records: data.records);
});
