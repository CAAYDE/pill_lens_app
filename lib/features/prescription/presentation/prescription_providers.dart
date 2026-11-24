import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/fake_prescription_repository.dart';
import '../domain/prescription_models.dart';
import '../domain/prescription_repository.dart';
import 'easy_auth/easy_auth_flow.dart';

final prescriptionRepositoryProvider = Provider<PrescriptionRepository>(
  (ref) => FakePrescriptionRepository(),
);

/// 내 처방 목록, 최신순. 간편인증으로 방금 불러온 처방을 앞에 합친다.
final prescriptionsProvider = FutureProvider<List<Prescription>>((ref) async {
  final imported = ref.watch(sessionPrescriptionsProvider);
  final saved = await ref
      .watch(prescriptionRepositoryProvider)
      .fetchPrescriptions();
  return [...imported, ...saved]
    ..sort((a, b) => comparePrescriptionDates(a.date, b.date));
});

/// 처방 하나. 09에서 확인 중인 처방, 불러온 처방, 저장된 처방 순으로 찾는다. 없으면 null.
final prescriptionProvider = FutureProvider.family<Prescription?, String>((
  ref,
  id,
) {
  final pending = ref.watch(prescriptionImportDraftProvider).results;
  final imported = ref.watch(sessionPrescriptionsProvider);
  for (final item in [...pending, ...imported]) {
    if (item.id == id) return item;
  }
  return ref.watch(prescriptionRepositoryProvider).fetchPrescription(id);
});

/// 「2026년 9월 30일」.
String formatKoreanDate(DateTime? date) =>
    date == null ? '조제일 정보 없음' : '${date.year}년 ${date.month}월 ${date.day}일';

/// 「2026.09.30」.
String formatDotDate(DateTime? date) => date == null
    ? '조제일 정보 없음'
    : '${date.year}.${date.month.toString().padLeft(2, '0')}.'
          '${date.day.toString().padLeft(2, '0')}';
