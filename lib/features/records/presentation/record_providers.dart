import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/session_controller.dart';
import '../../capture/presentation/capture_providers.dart';
import '../data/api_medication_record_repository.dart';
import '../domain/medication_record.dart';
import '../domain/medication_record_repository.dart';

final medicationRecordRepositoryProvider = Provider<MedicationRecordRepository>(
  (ref) => ApiMedicationRecordRepository(ref.watch(apiClientProvider)),
);

/// 서버에 저장된 내 복용 기록, 최신순(순서는 서버가 정함).
/// 홈 최근 확인 기록(1-d), 확인 기록의 촬영 기록 탭(2), 기록 상세(2-2-c)가 모두 이 목록을 본다.
///
/// 로그인하지 않았으면 비어 있고, 로그아웃하거나 다른 계정으로 로그인하면 다시 읽는다.
/// 저장, 제목 수정, 삭제 뒤에는 invalidate해서 새로 읽는다.
/// 실패하면 자동으로 다시 부르지 않고 「다시 시도」를 기다린다(처방 목록과 같은 방식).
final medicationRecordsProvider = FutureProvider<List<MedicationRecord>>((
  ref,
) async {
  if (ref.watch(sessionProvider) != SessionStatus.authenticated) {
    return const [];
  }
  return ref.watch(medicationRecordRepositoryProvider).fetchRecords();
}, retry: (retryCount, error) => null);

/// 결과 화면 알약 중 저장할 약(#102).
/// 「찾았어요」는 확정 약을 [ConfirmMethod.identified]로, 「후보 확인」은 사용자가 고른 약이 있을 때만
/// [ConfirmMethod.selected]로 넣는다. 고르지 않은 후보와 모르는 약은 넣지 않는다(서버에 저장하지 않음).
List<RecordDrugInput> recordDrugsFrom(List<CapturedPill> pills) => [
  for (final pill in pills)
    if (pill.pill.identifiedDrug case final drug?)
      (itemSeq: drug.itemSeq, method: ConfirmMethod.identified)
    else if (pill.chosenDrug case final drug?)
      (itemSeq: drug.itemSeq, method: ConfirmMethod.selected),
];

/// 「2026년 12월 18일 10시 59분」. 제목을 바꾸지 않은 기록의 이름(Figma 기본값, 10/28 회의).
String formatTakenAt(DateTime at) =>
    '${at.year}년 ${at.month}월 ${at.day}일 ${at.hour}시 ${at.minute}분';

/// 화면에 보일 기록 이름. 바꾼 제목이 없으면 확인 시각.
String recordTitle(MedicationRecord record) =>
    record.title ?? formatTakenAt(record.takenAt);

/// 기록 한 건(2-2-c). 상세 API가 없어 목록에서 찾는다. 없으면 null.
final medicationRecordProvider = Provider.autoDispose
    .family<AsyncValue<MedicationRecord?>, String>(
      (ref, id) => ref
          .watch(medicationRecordsProvider)
          .whenData((records) => records.where((r) => r.id == id).firstOrNull),
    );
