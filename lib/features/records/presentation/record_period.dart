// 2-2-f 확인 기록 기간 선택 시트(촬영 기록, 처방 내역)
// 서버 목록(#103, 처방 목록)에 기간 조건이 없어 받은 목록을 앱에서 거른다.
// 서버에 조건이 생길 때까지 기다리지 않는다. 한 사람의 기록은 많아야 하루 몇 건이라 다 받아도
// 무겁지 않고, 기간을 바꿀 때마다 서버를 부르지 않아도 된다. 조건이 생기면 이 거르기만 바꾸면 된다.
// 날짜는 테스트에서 고정하지 않고 늘 「오늘」 기준으로 계산한다(12월에 고정하면 1월에 깨짐).
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';

enum RecordPeriodKind {
  last1Month('최근 1개월', 1),
  last6Months('최근 6개월', 6),
  last1Year('최근 1년', 12);

  const RecordPeriodKind(this.label, this.months);

  final String label;

  /// 오늘에서 몇 달 거슬러 올라가는지.
  final int months;
}

/// 확인 기록 탭에서 보이는 기간. 촬영 기록과 처방 내역이 같이 쓴다.
/// 고를 수 있는 건 최근 1개월, 6개월, 1년뿐이다(12/13 지호, 전체 기간과 직접 고르기는 뺌).
class RecordPeriod {
  const RecordPeriod(this.kind);

  final RecordPeriodKind kind;

  /// 기간 칩 글자.
  String get label => kind.label;

  /// [at]이 이 기간 안인지. 날짜만 보고, 시작일은 오늘에서 [RecordPeriodKind.months]달 전 같은 날이다.
  /// 그달에 같은 날이 없으면(3월 31일의 한 달 전) 그달 마지막 날로 맞춘다.
  bool contains(DateTime at, DateTime now) {
    final targetMonth = DateTime(now.year, now.month - kind.months);
    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final start = DateTime(
      targetMonth.year,
      targetMonth.month,
      now.day > lastDay ? lastDay : now.day,
    );
    return !at.isBefore(start);
  }

  @override
  bool operator ==(Object other) => other is RecordPeriod && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;
}

/// 2-2-f. 고르고 「적용하기」를 누르면 새 기간, 닫으면 null.
Future<RecordPeriod?> showRecordPeriodSheet(
  BuildContext context,
  RecordPeriod current,
) => showModalBottomSheet<RecordPeriod>(
  context: context,
  isScrollControlled: true,
  backgroundColor: AppColors.bgSurface,
  barrierColor: AppColors.scrim,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
  ),
  builder: (context) => _RecordPeriodSheet(current: current),
);

class _RecordPeriodSheet extends StatefulWidget {
  const _RecordPeriodSheet({required this.current});

  final RecordPeriod current;

  @override
  State<_RecordPeriodSheet> createState() => _RecordPeriodSheetState();
}

class _RecordPeriodSheetState extends State<_RecordPeriodSheet> {
  late RecordPeriodKind _kind = widget.current.kind;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s24,
          AppSpacing.s12,
          AppSpacing.s24,
          AppSpacing.s16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lineDefault,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s20),
            Semantics(
              header: true,
              child: Text('기간 선택', style: textTheme.titleMedium),
            ),
            const SizedBox(height: AppSpacing.s8),
            for (final kind in RecordPeriodKind.values)
              _PeriodOption(
                kind: kind,
                selected: kind == _kind,
                onTap: () => setState(() => _kind = kind),
              ),
            const SizedBox(height: AppSpacing.s16),
            AppButton(
              label: '적용하기',
              onPressed: () => Navigator.of(context).pop(RecordPeriod(_kind)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodOption extends StatelessWidget {
  const _PeriodOption({
    required this.kind,
    required this.selected,
    required this.onTap,
  });

  final RecordPeriodKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AppColors.primary : AppColors.iconMuted,
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Text(
                  kind.label,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
