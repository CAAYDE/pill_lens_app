// 2-2-c 기록 상세의 병용금기, 같은 성분 확인(서버 #108, #111). 걸린 약은 약 카드 안에, 전체 상태는 위쪽 상자에 보인다.
// 안전 규칙 4: 등록된 사실만 쓴다. 「같이 먹지 마세요」, 「하나만 드세요」 같은 지시는 하지 않는다.
// 안전 규칙 5: 서버가 대조에서 뺀 약이 있을 수 있으므로 무엇이 확인되지 않는지 결과와 상관없이 늘 보인다.
// 복용 기간을 몰라 대조하지 못한 처방 약은 이름까지 보인다. 겹치는지 모르므로 약 카드의 칩으로는 만들지 않는다.
// 실패와 「없음」은 다른 문구로 나눈다. 확인 못 한 것을 없는 것처럼 보이지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../capture/presentation/same_shot_check.dart';
import '../domain/medication_record.dart';
import 'record_providers.dart';

const _namelessDrug = '이름 없는 약';

/// 상대 약이 있는 곳. 모르는 출처면 null.
String? warningSourceLabel(WarningSource source) => switch (source) {
  WarningSource.sameRecord => '이 기록에 있는 약',
  WarningSource.medicationRecord => '다른 촬영 기록에 있는 약',
  WarningSource.prescription => '처방 내역에 있는 약',
  WarningSource.unknown => null,
};

/// 위쪽 상자의 확인 상태.
class RecordWarningSummary extends ConsumerWidget {
  const RecordWarningSummary({super.key, required this.record});

  final MedicationRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s4,
      children: switch (ref.watch(recordWarningsProvider(record.id))) {
        // 다시 시도하는 동안에는 앞의 오류 대신 확인 중으로 보인다.
        AsyncValue(isLoading: true) => [
          Row(
            spacing: AppSpacing.s8,
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Expanded(child: Text('병용금기와 같은 성분을 확인하는 중이에요', style: muted)),
            ],
          ),
        ],
        AsyncData(:final value) => [
          Text(_combinationText(value), style: textTheme.bodyMedium),
          Text(_duplicateText(value), style: textTheme.bodyMedium),
          if (value.unchecked.isNotEmpty)
            _UncheckedDrugs(record: record, drugs: value.unchecked),
        ],
        _ => [
          Text('병용금기와 같은 성분 확인을 하지 못했어요.', style: textTheme.bodyMedium),
          TextButton(
            onPressed: () => ref.invalidate(recordWarningsProvider(record.id)),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
            ),
            child: const Text('다시 시도'),
          ),
        ],
      },
    );
  }

  static String _combinationText(RecordWarnings warnings) {
    final count = warnings.byDrug.values
        .where((drug) => drug.combinations.isNotEmpty)
        .length;
    if (count > 0) return '약 $count개에 병용금기로 등록된 조합이 있어요.';
    // 확인하지 못한 약과 걸릴 수 있으면 「없어요」로 끝내지 않는다(안전 규칙 5).
    return warnings.unchecked.any((drug) => drug.combinationWith.isNotEmpty)
        ? '확인한 약 중에는 병용금기로 등록된 조합이 없어요.'
        : '병용금기로 등록된 조합은 없어요.';
  }

  static String _duplicateText(RecordWarnings warnings) {
    final count = warnings.byDrug.values
        .where((drug) => drug.duplicates.isNotEmpty)
        .length;
    if (count > 0) return '약 $count개에 같은 성분으로 등록된 다른 약이 있어요.';
    return warnings.unchecked.any((drug) => drug.duplicateWith.isNotEmpty)
        ? '확인한 약 중에는 같은 성분으로 등록된 다른 약이 없어요.'
        : '같은 성분으로 등록된 다른 약은 없어요.';
  }
}

/// 약 목록 아래의 확인 범위, 빠질 수 있는 약, 출처. 위에 두면 약이 화면 밖으로 밀려서 내렸다(12/17 지호).
/// 확인 결과가 있을 때만 보인다. 걸린 약이 없어도 늘 보인다(안전 규칙 5).
class RecordWarningNotes extends ConsumerWidget {
  const RecordWarningNotes({super.key, required this.recordId});

  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warnings = ref.watch(recordWarningsProvider(recordId));
    if (warnings.isLoading || warnings.hasError || !warnings.hasValue) {
      return const SizedBox.shrink();
    }
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s4,
        children: [
          Text('이 기록의 약끼리, 그리고 복용 기간이 겹치는 다른 기록과 처방의 약을 확인했어요.', style: muted),
          Text('모르는 약, 품목 정보가 없는 처방 약, 자료에 성분이 없는 약은 확인되지 않아요.', style: muted),
          // 서버는 식약처 성분코드로 비교한다. 과립처럼 원료 형태가 다르면 코드가 따로다(서버 #115).
          Text('같은 성분이라도 원료 형태가 다르게 등록된 약은 빠질 수 있어요.', style: muted),
          Text('$combinationSource, 식약처 의약품 성분 정보', style: muted),
        ],
      ),
    );
  }
}

/// 복용 기간을 몰라 대조하지 못한 처방 약. 이름과, 이 기록의 어느 약과 관계있는지 적는다.
class _UncheckedDrugs extends StatelessWidget {
  const _UncheckedDrugs({required this.record, required this.drugs});

  final MedicationRecord record;
  final List<UncheckedDrug> drugs;

  String _names(List<String> itemSeqs) => [
    for (final itemSeq in itemSeqs)
      record.drugs
              .where((drug) => drug.itemSeq == itemSeq)
              .firstOrNull
              ?.drug
              ?.name ??
          _namelessDrug,
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.bgPage,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s8,
        children: [
          Text(
            '복용 기간을 몰라 확인하지 못한 처방 약 ${drugs.length}개',
            style: textTheme.labelMedium,
          ),
          for (final drug in drugs)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(drug.name ?? _namelessDrug, style: textTheme.bodyMedium),
                if (drug.combinationWith.isNotEmpty)
                  Text(
                    '병용금기로 등록된 이 기록의 약: ${_names(drug.combinationWith)}',
                    style: muted,
                  ),
                if (drug.duplicateWith.isNotEmpty)
                  Text(
                    '성분이 같은 이 기록의 약: ${_names(drug.duplicateWith)}',
                    style: muted,
                  ),
              ],
            ),
          Text('복용 기간이 겹치는지는 알 수 없어요.', style: muted),
        ],
      ),
    );
  }
}

/// 약 카드 안의 상대 약(병용금기 먼저, 그다음 같은 성분). 걸린 것이 없거나 아직 모르면
/// 아무것도 그리지 않는다(상태는 위쪽 상자가 보인다).
class RecordDrugWarnings extends ConsumerWidget {
  const RecordDrugWarnings({
    super.key,
    required this.recordId,
    required this.itemSeq,
  });

  final String recordId;
  final String itemSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warnings = switch (ref.watch(recordWarningsProvider(recordId))) {
      AsyncData(:final value) => value.byDrug[itemSeq],
      _ => null,
    };
    final chips = [
      for (final drug in warnings?.combinations ?? const <RelatedDrug>[])
        CombinationChip(
          text: drug.name ?? _namelessDrug,
          caption: warningSourceLabel(drug.source),
        ),
      for (final drug in warnings?.duplicates ?? const <RelatedDrug>[])
        CombinationChip.sameIngredient(
          text: drug.name ?? _namelessDrug,
          caption: warningSourceLabel(drug.source),
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s12,
        0,
        AppSpacing.s12,
        AppSpacing.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.s8,
        children: chips,
      ),
    );
  }
}
