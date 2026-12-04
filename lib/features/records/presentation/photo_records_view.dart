// 화면 2 확인 기록의 촬영 기록 탭(2-2-a 제목 편집, 2-2-e1 기록 없음, 2-2-f 기간 선택)
// 복용 기록 목록 API(#103)는 확인한 약만 돌려준다. 모르는 약과 고르지 않은 후보는 기록에 없어서
// Figma의 「4개 중 3개 식별, 모르는 약 1개」 대신 「확인한 약 N개」만 쓴다(12/4 지호).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../prescription/presentation/prescription_list_view.dart';
import '../domain/medication_record.dart';
import 'record_actions.dart';
import 'record_period.dart';
import 'record_providers.dart';

/// 카드 안에 미리 보이는 약 줄 수. 나머지는 「자세히 보기」(2-2-c)에서 본다.
const _previewDrugCount = 4;

/// 확인 기록 화면의 촬영 기록 탭 본문. 바깥 스크롤 안에 넣는다.
class PhotoRecordsView extends ConsumerStatefulWidget {
  const PhotoRecordsView({super.key});

  @override
  ConsumerState<PhotoRecordsView> createState() => _PhotoRecordsViewState();
}

class _PhotoRecordsViewState extends ConsumerState<PhotoRecordsView> {
  RecordPeriod _period = const RecordPeriod.thisMonth();

  /// 제목을 고치고 있는 기록 id(2-2-a). 한 번에 하나만.
  String? _editingId;

  Future<void> _pickPeriod() async {
    final picked = await showRecordPeriodSheet(context, _period);
    if (picked != null && mounted) setState(() => _period = picked);
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(medicationRecordsProvider);
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s12,
      children: [
        RecordFilterBar(
          periodLabel: _period.chipLabel(now),
          onPeriod: _pickPeriod,
        ),
        ...switch (records) {
          AsyncData(:final value) when value.isEmpty => [const _EmptyRecords()],
          AsyncData(:final value) => _grouped(
            value.where((r) => _period.contains(r.takenAt, now)).toList(),
            now,
          ),
          AsyncError() => [
            _LoadFailed(
              onRetry: () => ref.invalidate(medicationRecordsProvider),
            ),
          ],
          _ => const [
            Padding(
              padding: EdgeInsets.all(AppSpacing.s24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        },
      ],
    );
  }

  /// 날짜마다 「12월 18일 1건」 머리를 붙인다. 목록은 이미 최신순이다.
  List<Widget> _grouped(List<MedicationRecord> records, DateTime now) {
    if (records.isEmpty) return [const _EmptyRecords(filtered: true)];
    final widgets = <Widget>[];
    DateTime? day;
    for (final record in records) {
      final at = record.takenAt;
      final recordDay = DateTime(at.year, at.month, at.day);
      if (recordDay != day) {
        day = recordDay;
        final count = records
            .where(
              (other) =>
                  other.takenAt.year == at.year &&
                  other.takenAt.month == at.month &&
                  other.takenAt.day == at.day,
            )
            .length;
        widgets.add(
          _DayHeader(
            title: at.year == now.year
                ? '${at.month}월 ${at.day}일'
                : '${at.year}년 ${at.month}월 ${at.day}일',
            count: count,
          ),
        );
      }
      widgets.add(
        RecordCard(
          record: record,
          editing: record.id == _editingId,
          onEdit: () => setState(() => _editingId = record.id),
          onEditDone: () => setState(() => _editingId = null),
        ),
      );
    }
    return widgets;
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Text(
            '$count건',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 촬영 기록 카드 한 장(2). ··· 를 누르면 제목 편집(2-2-a)으로 바뀐다.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.record,
    required this.editing,
    required this.onEdit,
    required this.onEditDone,
  });

  final MedicationRecord record;
  final bool editing;
  final VoidCallback onEdit;
  final VoidCallback onEditDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final preview = record.drugs.take(_previewDrugCount).toList();
    final hidden = record.drugs.length - preview.length;

    void openDetail() => context.pushNamed(
      Routes.recordDetail,
      pathParameters: {'id': record.id},
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (editing)
            RecordTitleEditor(record: record, onDone: onEditDone)
          else
            Row(
              spacing: AppSpacing.s8,
              children: [
                Expanded(
                  child: Text(
                    recordTitle(record),
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: '이름 바꾸기와 지우기',
                  child: InkResponse(
                    radius: 22,
                    onTap: onEdit,
                    child: SvgPicture.asset(
                      'assets/icons/more_32.svg',
                      width: 32,
                      height: 32,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            '확인한 약 ${record.drugs.length}개',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                for (final (index, drug) in preview.indexed)
                  RecordDrugLine(number: index + 1, drug: drug),
                if (hidden > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      '외 $hidden개',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          InkWell(
            onTap: openDetail,
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 2,
                children: [
                  Text(
                    '자세히 보기',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  SvgPicture.asset(
                    'assets/icons/chevron_right_18_primary.svg',
                    width: 18,
                    height: 18,
                    excludeFromSemantics: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「찾았어요」 또는 「직접 고름」. 결과 화면(1-1-2, 1-1-2h)과 같은 말.
String confirmMethodLabel(ConfirmMethod method) => switch (method) {
  ConfirmMethod.identified => '찾았어요',
  ConfirmMethod.selected => '직접 고름',
};

/// 약 이름 아래 한 줄(각인, 없으면 제형).
String? recordDrugSubtitle(MedicationRecordDrug item) {
  final drug = item.drug;
  if (drug == null) return '약 정보를 찾지 못했어요';
  return drug.printLine ?? drug.formLabel;
}

/// 카드 안 약 한 줄. 누르면 약 상세(1-1-3).
class RecordDrugLine extends StatelessWidget {
  const RecordDrugLine({super.key, required this.number, required this.drug});

  final int number;
  final MedicationRecordDrug drug;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = recordDrugSubtitle(drug);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 10,
        children: [
          RecordNumberDot(number: number),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  drug.drug?.name ?? '이름 없는 약',
                  style: textTheme.labelMedium,
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            confirmMethodLabel(drug.method),
            style: textTheme.bodySmall?.copyWith(
              color: drug.method == ConfirmMethod.identified
                  ? AppColors.primary
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (drug.drug != null)
            SvgPicture.asset(
              'assets/icons/chevron_right_18.svg',
              width: 18,
              height: 18,
              excludeFromSemantics: true,
            ),
        ],
      ),
    );
    if (drug.drug == null) return row;
    return InkWell(
      onTap: () => context.pushNamed(
        Routes.drugInfo,
        pathParameters: {'itemSeq': drug.itemSeq},
      ),
      child: row,
    );
  }
}

/// 연한 인디고 원 안의 번호(Figma 2).
class RecordNumberDot extends StatelessWidget {
  const RecordNumberDot({super.key, required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.primaryTint,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// 2-2-e1 기록 없음. [filtered]면 기록은 있지만 고른 기간에 없을 때.
class _EmptyRecords extends StatelessWidget {
  const _EmptyRecords({this.filtered = false});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.brandSurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.schedule,
                color: AppColors.primary,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            filtered ? '이 기간에는 촬영 기록이 없어요' : '아직 촬영 기록이 없어요',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            filtered
                ? '기간을 바꾸면 다른 기록을 볼 수 있어요.'
                : '알약을 찍고 결과 화면에서 기록에 저장 버튼을\n누르면 여기에 모여요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (!filtered) ...[
            const SizedBox(height: AppSpacing.s16),
            FilledButton(
              onPressed: () => context.pushNamed(Routes.capture),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                textStyle: textTheme.labelMedium,
              ),
              child: const Text('알약 촬영하기'),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('촬영 기록을 불러오지 못했어요.', style: Theme.of(context).textTheme.bodySmall),
        TextButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    );
  }
}
