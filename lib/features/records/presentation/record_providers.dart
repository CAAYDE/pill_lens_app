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
/// 그래도 학습용으로 알약마다 정답을 남길 수 있게 같은 약 여러 알을 합치지 않고 그대로 보낸다(#112).
/// 기록에는 서버가 하나로 합치고, 하나라도 직접 골랐으면 selected로 둔다(#102).
/// 앱이 합치면 AI가 확정한 알까지 「직접 고름」으로 가서 학습 정답이 틀어진다.
///
/// 서버는 기록 하나에 식별 하나만 받는다. 다시 찍은 알약이 있으면 사진이 여러 장이라,
/// 하나를 골라 연결하고 다른 식별의 알약은 번호 없이 보낸다. 직접 고른 약이 많은 식별이 먼저다.
/// AI가 하나로 못 정한 알약의 정답이라 학습에 쓰이고, 확정만 있는 사진은 대부분 보내지 않는다(#106).
/// 그다음은 저장할 약이 많은 것, 같으면 앞 알약 것.
RecordInput recordInputFrom(List<CapturedPill> pills) {
  final saved = [
    for (final pill in pills)
      if (pill.pill.identifiedDrug case final drug?)
        (drug.itemSeq, ConfirmMethod.identified, pill.pill.source)
      else if (pill.chosenDrug case final drug?)
        (drug.itemSeq, ConfirmMethod.selected, pill.pill.source),
  ];
  final scores = <String, int>{};
  for (final (_, method, source) in saved) {
    if (source == null) continue;
    // 직접 고른 약 하나가 확정 약을 모두 합친 것보다 앞선다.
    final score = method == ConfirmMethod.selected ? saved.length + 1 : 1;
    scores.update(
      source.identifyId,
      (sum) => sum + score,
      ifAbsent: () => score,
    );
  }
  String? identifyId;
  for (final MapEntry(key: id, value: score) in scores.entries) {
    if (identifyId == null || score > scores[identifyId]!) identifyId = id;
  }

  final drugs = <RecordDrugInput>[
    for (final (itemSeq, method, source) in saved)
      (
        itemSeq: itemSeq,
        method: method,
        pillIndex: source != null && source.identifyId == identifyId
            ? source.index
            : null,
      ),
  ];
  // 학습용 연결 때문에 기록 저장이 막히면 안 된다. 서버 제한을 넘으면 연결을 빼고 약만 합쳐 보낸다.
  final overLimit =
      drugs.length > _maxRecordDrugs ||
      drugs.any((drug) => (drug.pillIndex ?? 0) > _maxPillIndex);
  return overLimit
      ? (identifyId: null, drugs: _merged(drugs))
      : (identifyId: identifyId, drugs: drugs);
}

/// 서버 제한(`drugs` 50개, `pillIndex` 99).
const _maxRecordDrugs = 50;
const _maxPillIndex = 99;

/// 같은 약을 하나로. 합치는 기준은 서버 #102와 같다.
List<RecordDrugInput> _merged(List<RecordDrugInput> drugs) {
  final byItemSeq = <String, ConfirmMethod>{};
  for (final drug in drugs) {
    byItemSeq.update(
      drug.itemSeq,
      (method) => method == ConfirmMethod.selected ? method : drug.method,
      ifAbsent: () => drug.method,
    );
  }
  return [
    for (final MapEntry(key: itemSeq, value: method) in byItemSeq.entries)
      (itemSeq: itemSeq, method: method, pillIndex: null),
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
