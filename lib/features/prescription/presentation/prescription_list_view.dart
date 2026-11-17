// 화면 1-2 / 2-1 확인 기록의 처방 내역 탭, 1-2-e 처방 없음
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/prescription_models.dart';
import 'prescription_providers.dart';

/// 처방 카드 안에 미리 보이는 약 줄 수. 나머지는 「자세히 보기」에서 본다.
const _previewDrugCount = 3;

/// 확인 기록 화면의 처방 내역 탭 본문. 바깥 스크롤 안에 넣는다.
class PrescriptionListView extends ConsumerWidget {
  const PrescriptionListView({super.key});

  void _pending(BuildContext context) => showAppToast(context, '준비 중이에요');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescriptions = ref.watch(prescriptionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s12,
      children: [
        // TODO(2-2-f, 2-2-g): 기간, 정렬 시트가 생기면 연결한다.
        RecordFilterBar(
          periodLabel: '최근 1년',
          onPeriod: () => _pending(context),
          onSort: () => _pending(context),
        ),
        ...switch (prescriptions) {
          AsyncData(:final value) when value.isEmpty => [
            const _EmptyPrescriptions(),
          ],
          AsyncData(:final value) => _grouped(context, value),
          AsyncError() => [
            _LoadFailed(onRetry: () => ref.invalidate(prescriptionsProvider)),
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

  /// 달마다 「2026년 9월 2건」 머리를 붙인다. 목록은 이미 최신순이다.
  List<Widget> _grouped(BuildContext context, List<Prescription> items) {
    final widgets = <Widget>[];
    DateTime? month;
    var firstGroup = true;
    for (final item in items) {
      final date = item.date;
      final itemMonth = date == null ? null : DateTime(date.year, date.month);
      if (firstGroup || itemMonth != month) {
        firstGroup = false;
        month = itemMonth;
        final count = items
            .where(
              (other) =>
                  other.date?.year == itemMonth?.year &&
                  other.date?.month == itemMonth?.month,
            )
            .length;
        widgets.add(
          _MonthHeader(
            title: itemMonth == null
                ? '조제일 정보 없음'
                : '${itemMonth.year}년 ${itemMonth.month}월',
            count: count,
          ),
        );
      }
      widgets.add(
        PrescriptionCard(prescription: item, onMore: () => _pending(context)),
      );
    }
    return widgets;
  }
}

/// 「최근 1년 ▾」 기간 칩과 「최신순」 정렬. 촬영 기록 탭도 같은 모양을 쓴다.
class RecordFilterBar extends StatelessWidget {
  const RecordFilterBar({
    super.key,
    required this.periodLabel,
    required this.onPeriod,
    required this.onSort,
  });

  final String periodLabel;
  final VoidCallback onPeriod;
  final VoidCallback onSort;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Material(
            color: AppColors.bgSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: const BorderSide(color: Color(0xFFC9CED5)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onPeriod,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  spacing: AppSpacing.s8,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/calendar_days.svg',
                      width: 16,
                      height: 16,
                      excludeFromSemantics: true,
                    ),
                    Text(periodLabel, style: textTheme.bodySmall),
                    SvgPicture.asset(
                      'assets/icons/chevron_down.svg',
                      width: 14,
                      height: 14,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          InkWell(
            onTap: onSort,
            child: SizedBox(
              height: 44,
              child: Row(
                spacing: AppSpacing.s4,
                children: [
                  Text(
                    '최신순',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SvgPicture.asset(
                    'assets/icons/sort_desc.svg',
                    width: 16,
                    height: 16,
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

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Text(
          '$count건',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// 등록 방식 배지(간편인증, 처방전 촬영, 직접 입력).
class PrescriptionSourceBadge extends StatelessWidget {
  const PrescriptionSourceBadge({
    super.key,
    required this.source,
    this.outlined = false,
  });

  final PrescriptionSource source;

  /// 1-2-C처럼 연한 바탕에 테두리를 두를 때.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: outlined ? AppColors.brandSurface : AppColors.primaryTint,
        borderRadius: BorderRadius.circular(outlined ? 12 : AppRadius.sm),
        border: outlined ? Border.all(color: const Color(0xFFBABAD8)) : null,
      ),
      child: Text(
        source.label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// 처방 카드 한 장(1-2). 약은 [_previewDrugCount]줄까지 보이고 「자세히 보기」로 1-2-C에 간다.
class PrescriptionCard extends StatelessWidget {
  const PrescriptionCard({
    super.key,
    required this.prescription,
    required this.onMore,
  });

  final Prescription prescription;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final place = prescription.placeLine;
    final preview = prescription.drugs.take(_previewDrugCount).toList();

    void openDetail() => context.pushNamed(
      Routes.prescriptionDetail,
      pathParameters: {'id': prescription.id},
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
          Row(
            spacing: AppSpacing.s8,
            children: [
              Expanded(
                child: Text(
                  formatKoreanDate(prescription.date),
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              PrescriptionSourceBadge(source: prescription.source),
              // TODO(1-2): 처방 고치기, 지우기 메뉴는 API가 생기면 연결한다.
              Semantics(
                button: true,
                label: '더 보기',
                child: InkResponse(
                  radius: 22,
                  onTap: onMore,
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
          if (place != null) ...[
            const SizedBox(height: 10),
            Text(
              place,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                for (final drug in preview)
                  DrugRow(
                    drug: drug,
                    leading: const PillMark(),
                    onTap: () => context.pushNamed(
                      Routes.drugDetail,
                      pathParameters: {
                        'id': prescription.id,
                        'index': '${prescription.drugs.indexOf(drug)}',
                      },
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

/// 약 줄 앞의 알약 모양 표시.
class PillMark extends StatelessWidget {
  const PillMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.brandSurface,
        shape: BoxShape.circle,
      ),
      child: Container(
        width: 14,
        height: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.iconMuted, width: 1.5),
        ),
      ),
    );
  }
}

/// 약 이름과 「1회 1정, 하루 3회, 3일」 한 줄. 누르면 1-2-A 약품 상세로 간다.
class DrugRow extends StatelessWidget {
  const DrugRow({
    super.key,
    required this.drug,
    required this.onTap,
    this.leading,
    this.verticalPadding = 10,
  });

  final PrescribedDrug drug;
  final VoidCallback onTap;
  final Widget? leading;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dose = drug.doseLine;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: verticalPadding),
        child: Row(
          spacing: 10,
          children: [
            ?leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(drug.name, style: textTheme.labelMedium),
                  if (dose != null)
                    Text(
                      dose,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            SvgPicture.asset(
              'assets/icons/chevron_right_18.svg',
              width: 18,
              height: 18,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// 1-2-e 처방 없음.
class _EmptyPrescriptions extends StatelessWidget {
  const _EmptyPrescriptions();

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
              child: SvgPicture.asset(
                'assets/icons/clipboard_28.svg',
                width: 28,
                height: 28,
                excludeFromSemantics: true,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            '등록된 처방이 없어요',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            '처방전 촬영, 약 이름 검색, 간편인증으로\n등록할 수 있어요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          FilledButton(
            onPressed: () => context.pushNamed(Routes.prescriptionAdd),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              textStyle: textTheme.labelMedium,
            ),
            child: const Text('처방 등록하기'),
          ),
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
        Text('처방 내역을 불러오지 못했어요.', style: Theme.of(context).textTheme.bodySmall),
        TextButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    );
  }
}
