// 화면 1-2-A / 2-1-A 약품 상세 정보 (처방 약 한 개)
// 처방에 담긴 값을 보이고, 카탈로그와 연결된 약(itemSeq 있음)이면 아래에 DUR을 붙인다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_header.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/drug_info_page.dart';
import '../../catalog/presentation/dur_section.dart';
import '../domain/prescription_models.dart';
import 'prescription_list_view.dart';
import 'prescription_providers.dart';

class DrugDetailPage extends ConsumerWidget {
  const DrugDetailPage({
    super.key,
    required this.prescriptionId,
    required this.index,
  });

  final String prescriptionId;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prescription = ref.watch(prescriptionProvider(prescriptionId));
    final value = prescription.value;
    final drug = value != null && index >= 0 && index < value.drugs.length
        ? value.drugs[index]
        : null;

    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '약품 상세 정보'),
      body: switch ((prescription, drug)) {
        (_, final PrescribedDrug drug) => _Body(
          prescription: value!,
          drug: drug,
        ),
        (AsyncLoading(), _) => const Center(child: CircularProgressIndicator()),
        _ => Center(
          child: Text(
            '약 정보를 찾지 못했어요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.prescription, required this.drug});

  final Prescription prescription;
  final PrescribedDrug drug;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = prescription.hasPrescribedDate ? '조제일' : '등록일';

    final doseRows = [
      if (drug.dosePerTime != null) ('1회 복용량', drug.dosePerTime!),
      if (drug.timesPerDay != null) ('하루 복용 횟수', '${drug.timesPerDay}회'),
      if (drug.days != null) ('복용 기간', '${drug.days}일'),
    ];
    final drugRows = [
      if (drug.ingredients != null) ('성분과 함량', drug.ingredients!),
    ];
    final placeRows = [
      (dateLabel, '${formatDotDate(prescription.date)}.'),
      if (prescription.clinicName != null) ('의료기관', prescription.clinicName!),
      if (prescription.pharmacyName != null)
        ('조제 약국', prescription.pharmacyName!),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s20,
        AppSpacing.s12,
        AppSpacing.s20,
        AppSpacing.s32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppColors.brandSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              spacing: AppSpacing.s12,
              children: [
                const PillMark(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.s4,
                    children: [
                      Text(
                        drug.name,
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (drug.effect != null)
                        Text(
                          drug.effect!,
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
          if (doseRows.isNotEmpty) _Section(title: '복용 정보', rows: doseRows),
          if (drugRows.isNotEmpty) _Section(title: '약품 정보', rows: drugRows),
          _Section(title: '처방과 조제 정보', rows: placeRows),
          const SizedBox(height: AppSpacing.s20),
          _CatalogPart(itemSeq: drug.itemSeq),
        ],
      ),
    );
  }
}

/// 카탈로그와 연결된 약이면 DUR(「약사에게 확인할 항목」)과 약 정보 더 보기를 붙인다.
/// 연결이 안 된 약은 DUR이 「없다」가 아니라 「확인하지 못했다」고 알린다.
class _CatalogPart extends ConsumerWidget {
  const _CatalogPart({required this.itemSeq});

  final String? itemSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final seq = itemSeq;
    if (seq == null) {
      return Text(
        '이 약은 약 정보와 연결되지 않아 DUR 주의사항을 확인하지 못했어요. 궁금한 점은 약사에게 확인하세요.',
        style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
      );
    }
    return switch (ref.watch(catalogDrugProvider(seq))) {
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DurSection(drug: value),
          const SizedBox(height: AppSpacing.s12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.pushNamed(
                Routes.drugInfo,
                pathParameters: {'itemSeq': seq},
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right, size: 20),
              label: const Text('약품 정보 더 보기'),
            ),
          ),
        ],
      ),
      AsyncError(:final error) => CatalogLoadFailed(
        error: error,
        onRetry: () => ref.invalidate(catalogDrugProvider(seq)),
      ),
      _ => const Padding(
        padding: EdgeInsets.all(AppSpacing.s16),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lineDefault)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          for (final (label, value) in rows)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 147,
                  child: Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
