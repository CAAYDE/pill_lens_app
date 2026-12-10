// 2-2-f 촬영 기록 기간 선택 시트
// 서버 목록(#103)에 기간 조건이 없어 받은 목록을 앱에서 거른다.
// 서버에 조건이 생길 때까지 기다리지 않는다. 한 사람의 기록은 많아야 하루 몇 건이라 다 받아도
// 무겁지 않고, 기간을 바꿀 때마다 서버를 부르지 않아도 된다. 조건이 생기면 이 거르기만 바꾸면 된다.
// 날짜는 테스트에서 고정하지 않고 늘 「오늘」 기준으로 계산한다(12월에 고정하면 1월에 깨짐).
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';

enum RecordPeriodKind {
  all('전체 기간'),
  thisMonth('이번 달'),
  lastMonth('지난달'),
  last3Months('최근 3개월'),
  custom('시작일과 종료일 직접 고르기');

  const RecordPeriodKind(this.label);

  final String label;
}

/// 촬영 기록 탭에서 보이는 기간. 처음에는 이번 달(Figma 「12월 전체」).
class RecordPeriod {
  const RecordPeriod(this.kind, {this.range});

  const RecordPeriod.thisMonth() : this(RecordPeriodKind.thisMonth);

  final RecordPeriodKind kind;

  /// [RecordPeriodKind.custom]일 때 고른 날짜(끝 날짜 포함).
  final DateTimeRange? range;

  /// 기간 칩 글자. 「12월 전체」, 「11월 전체」, 「12월 1일부터 12월 18일까지」.
  String chipLabel(DateTime now) {
    switch (kind) {
      case RecordPeriodKind.thisMonth:
        return '${now.month}월 전체';
      case RecordPeriodKind.lastMonth:
        return '${DateTime(now.year, now.month - 1).month}월 전체';
      case RecordPeriodKind.custom when range != null:
        final range = this.range!;
        return '${_day(range.start)}부터 ${_day(range.end)}까지';
      case _:
        return kind.label;
    }
  }

  /// [at]이 이 기간 안인지. 날짜만 본다.
  bool contains(DateTime at, DateTime now) {
    final (start, end) = switch (kind) {
      RecordPeriodKind.all => (null, null),
      RecordPeriodKind.thisMonth => (
        DateTime(now.year, now.month),
        DateTime(now.year, now.month + 1),
      ),
      RecordPeriodKind.lastMonth => (
        DateTime(now.year, now.month - 1),
        DateTime(now.year, now.month),
      ),
      RecordPeriodKind.last3Months => (
        DateTime(now.year, now.month - 2),
        DateTime(now.year, now.month + 1),
      ),
      RecordPeriodKind.custom => (
        range == null ? null : _dateOnly(range!.start),
        range == null
            ? null
            : _dateOnly(range!.end).add(const Duration(days: 1)),
      ),
    };
    if (start != null && at.isBefore(start)) return false;
    if (end != null && !at.isBefore(end)) return false;
    return true;
  }

  static String _day(DateTime d) => '${d.month}월 ${d.day}일';
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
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
  late DateTimeRange? _range = widget.current.range;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2026),
      lastDate: now,
      initialDateRange: _range,
      helpText: '기간 고르기',
      saveText: '확인',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _kind = RecordPeriodKind.custom;
      _range = picked;
    });
  }

  void _apply() {
    if (_kind == RecordPeriodKind.custom && _range == null) {
      _pickRange();
      return;
    }
    Navigator.of(context).pop(
      RecordPeriod(
        _kind,
        range: _kind == RecordPeriodKind.custom ? _range : null,
      ),
    );
  }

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
                detail: kind == RecordPeriodKind.custom && _range != null
                    ? RecordPeriod(
                        kind,
                        range: _range,
                      ).chipLabel(DateTime.now())
                    : null,
                onTap: kind == RecordPeriodKind.custom
                    ? _pickRange
                    : () => setState(() => _kind = kind),
              ),
            const SizedBox(height: AppSpacing.s16),
            AppButton(label: '적용하기', onPressed: _apply),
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
    this.detail,
  });

  final RecordPeriodKind kind;
  final bool selected;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final detail = this.detail;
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kind.label,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
