// 2-2-c 기록 상세의 병용금기 확인(서버 #108). 걸린 약은 약 카드 안에, 전체 상태는 위쪽 상자에 보인다.
// 안전 규칙 4: 등록된 사실만 쓴다. 「같이 먹지 마세요」 같은 지시는 하지 않는다.
// 안전 규칙 5: 서버가 대조에서 뺀 약이 있을 수 있으므로 무엇이 확인되지 않는지 결과와 상관없이 늘 보인다.
// 실패와 「없음」은 다른 문구로 나눈다. 확인 못 한 것을 없는 것처럼 보이지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../capture/presentation/same_shot_check.dart';
import '../domain/medication_record.dart';
import 'record_providers.dart';

/// 상대 약이 있는 곳. 모르는 출처면 null.
String? warningSourceLabel(WarningSource source) => switch (source) {
  WarningSource.sameRecord => '이 기록에 있는 약',
  WarningSource.medicationRecord => '다른 촬영 기록에 있는 약',
  WarningSource.prescription => '처방 내역에 있는 약',
  WarningSource.unknown => null,
};

/// 위쪽 상자의 병용금기 확인 상태.
class RecordWarningSummary extends ConsumerWidget {
  const RecordWarningSummary({super.key, required this.recordId});

  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s4,
      children: switch (ref.watch(recordWarningsProvider(recordId))) {
        // 다시 시도하는 동안에는 앞의 오류 대신 확인 중으로 보인다.
        AsyncValue(isLoading: true) => [
          Row(
            spacing: AppSpacing.s8,
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Expanded(child: Text('병용금기를 확인하는 중이에요', style: muted)),
            ],
          ),
        ],
        AsyncData(:final value) => [
          Text(_resultText(value), style: textTheme.bodyMedium),
          Text('이 기록의 약끼리, 그리고 복용 기간이 겹치는 다른 기록과 처방의 약을 확인했어요.', style: muted),
          Text(
            '모르는 약, 품목 정보나 복용 기간이 없는 처방 약, 병용금기 자료에 성분이 없는 약은 확인되지 않아요.',
            style: muted,
          ),
          Text(combinationSource, style: muted),
        ],
        _ => [
          Text('병용금기 확인을 하지 못했어요.', style: textTheme.bodyMedium),
          TextButton(
            onPressed: () => ref.invalidate(recordWarningsProvider(recordId)),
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

  static String _resultText(Map<String, List<CombinationWarning>> warnings) {
    final count = warnings.values.where((list) => list.isNotEmpty).length;
    return count == 0 ? '병용금기로 등록된 조합은 없어요.' : '약 $count개에 병용금기로 등록된 조합이 있어요.';
  }
}

/// 약 카드 안의 병용금기 상대 약. 걸린 것이 없거나 아직 모르면 아무것도 그리지 않는다(상태는 위쪽 상자가 보인다).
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
      AsyncData(:final value) => value[itemSeq] ?? const <CombinationWarning>[],
      _ => const <CombinationWarning>[],
    };
    if (warnings.isEmpty) return const SizedBox.shrink();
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
        children: [
          for (final warning in warnings)
            CombinationChip(
              text: warning.name ?? '이름 없는 약',
              caption: warningSourceLabel(warning.source),
            ),
        ],
      ),
    );
  }
}
