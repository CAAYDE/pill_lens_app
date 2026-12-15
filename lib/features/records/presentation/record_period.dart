// 2-2-f 확인 기록 기간 드롭다운(촬영 기록, 처방 내역)
// 서버 목록(#103, 처방 목록)에 기간 조건이 없어 받은 목록을 앱에서 거른다.
// 서버에 조건이 생길 때까지 기다리지 않는다. 한 사람의 기록은 많아야 하루 몇 건이라 다 받아도
// 무겁지 않고, 기간을 바꿀 때마다 서버를 부르지 않아도 된다. 조건이 생기면 이 거르기만 바꾸면 된다.
// 날짜는 테스트에서 고정하지 않고 늘 「오늘」 기준으로 계산한다(12월에 고정하면 1월에 깨짐).
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';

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

/// 2-2-f. [anchorContext] 칩 바로 아래에 기간 드롭다운을 연다. 누르면 바로 그 기간, 바깥을 누르면 null.
/// 항목이 셋뿐이라 시트와 「적용하기」 대신 드롭다운으로 바꿈(12/13 지호).
Future<RecordPeriod?> showRecordPeriodMenu(
  BuildContext anchorContext,
  RecordPeriod current,
) async {
  final box = anchorContext.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(anchorContext).overlay!.context.findRenderObject()!
          as RenderBox;
  final topLeft = box.localToGlobal(
    Offset(0, box.size.height + AppSpacing.s4),
    ancestor: overlay,
  );
  final kind = await showMenu<RecordPeriodKind>(
    context: anchorContext,
    position: RelativeRect.fromRect(
      topLeft & box.size,
      Offset.zero & overlay.size,
    ),
    color: AppColors.bgSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: const BorderSide(color: AppColors.lineDefault),
    ),
    items: [
      for (final kind in RecordPeriodKind.values)
        PopupMenuItem(
          value: kind,
          height: 48,
          child: _PeriodItem(kind: kind, selected: kind == current.kind),
        ),
    ],
  );
  return kind == null ? null : RecordPeriod(kind);
}

class _PeriodItem extends StatelessWidget {
  const _PeriodItem({required this.kind, required this.selected});

  final RecordPeriodKind kind;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      child: Row(
        spacing: AppSpacing.s12,
        children: [
          Expanded(
            child: Text(
              kind.label,
              style: textTheme.bodyLarge?.copyWith(
                color: selected ? AppColors.primary : null,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          // 색만으로 고른 것을 나타내지 않도록 체크 표시를 같이 둔다.
          if (selected)
            const Icon(Icons.check, color: AppColors.primary, size: 20),
        ],
      ),
    );
  }
}
