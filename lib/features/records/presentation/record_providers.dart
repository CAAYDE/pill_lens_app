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
///
/// 기록은 알 수가 아니라 어떤 약을 확인했는지 남긴다(처방 없이도 식별 후보를 좁히는 데 씀, 12/5 지호).
/// 같은 약이 여러 알이면 한 번만 넣고, 하나라도 직접 골랐으면 selected로 둔다(서버 #102 합치기와 같음).
/// 서버가 어차피 합치더라도 앱이 먼저 합친다. 안 그러면 1-1-4 시트에는 이름이 두 번 보이고
/// 목록에는 한 번 보여서, 같은 저장 결과가 화면마다 다르게 보인다.
/// selected를 우선하는 이유: 한 알이라도 사람이 골랐으면 그 약은 AI만으로 확정된 게 아니다.
List<RecordDrugInput> recordDrugsFrom(List<CapturedPill> pills) {
  final byItemSeq = <String, ConfirmMethod>{};
  for (final pill in pills) {
    final RecordDrugInput? input = switch (pill) {
      _ when pill.pill.identifiedDrug != null => (
        itemSeq: pill.pill.identifiedDrug!.itemSeq,
        method: ConfirmMethod.identified,
      ),
      _ when pill.chosenDrug != null => (
        itemSeq: pill.chosenDrug!.itemSeq,
        method: ConfirmMethod.selected,
      ),
      _ => null,
    };
    if (input == null) continue;
    byItemSeq.update(
      input.itemSeq,
      (method) => method == ConfirmMethod.selected ? method : input.method,
      ifAbsent: () => input.method,
    );
  }
  return [
    for (final MapEntry(key: itemSeq, value: method) in byItemSeq.entries)
      (itemSeq: itemSeq, method: method),
  ];
}

/// 직접 지정한 제목이 없을 때 쓰는 촬영 일시.
String formatTakenAt(DateTime at, {String separator = ' '}) {
  final hour = at.hour.toString().padLeft(2, '0');
  final minute = at.minute.toString().padLeft(2, '0');
  return '${at.year}년 ${at.month}월 ${at.day}일$separator$hour:$minute';
}

/// 화면에 보일 기록 이름. 바꾼 제목이 없으면 확인 시각.
String recordTitle(MedicationRecord record) =>
    record.title ?? formatTakenAt(record.takenAt);

/// 기록 한 건(2-2-c). 목록에서 찾는다. 없으면 null.
/// 목록에 이미 약 정보까지 다 들어 있고, 같은 목록을 보니 목록과 상세가 서로 다른 내용을 보일 일도 없다.
/// 목록에 없는 병용금기만 상세 API에서 따로 읽는다([recordWarningsProvider]).
final medicationRecordProvider = Provider.autoDispose
    .family<AsyncValue<MedicationRecord?>, String>(
      (ref, id) => ref
          .watch(medicationRecordsProvider)
          .whenData((records) => records.where((r) => r.id == id).firstOrNull),
    );

/// 기록의 약마다 병용금기로 등록된 내 약(상세 API, 서버 #108). 키는 기록 id.
/// 다른 기록이나 처방이 바뀌면 결과도 바뀌므로 상세를 열 때마다 새로 읽는다(autoDispose).
/// 실패해도 기록은 그대로 보이고, 병용금기 자리에만 「다시 시도」가 나온다.
final recordWarningsProvider = FutureProvider.autoDispose
    .family<Map<String, List<CombinationWarning>>, String>(
      (ref, id) => ref
          .watch(medicationRecordRepositoryProvider)
          .fetchCombinationWarnings(id),
      retry: (retryCount, error) => null,
    );
