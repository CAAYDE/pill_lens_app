// 화면 1-2-A / 2-1-A 약품 상세 정보 (처방 약 한 개)
// 처방에 담긴 값을 보이고, 카탈로그와 연결된 약(itemSeq 있음)이면 효능 분류, 제조사, DUR을 같은 화면에 붙인다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// 처방 값과 카탈로그 값을 한 화면에 모은다(11/25, 옛 1-1-3 「약품 정보 더 보기」를 합침).
class _Body extends ConsumerWidget {
  const _Body({required this.prescription, required this.drug});

  final Prescription prescription;
  final PrescribedDrug drug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = prescription.hasPrescribedDate ? '조제일' : '등록일';
    final seq = drug.itemSeq;
    final catalog = seq == null ? null : ref.watch(catalogDrugProvider(seq));
    final info = catalog?.value;

    final doseRows = [
      if (drug.dosePerTime != null) ('1회 복용량', drug.dosePerTime!),
      if (drug.timesPerDay != null) ('하루 복용 횟수', '${drug.timesPerDay}회'),
      if (drug.days != null) ('복용 기간', '${drug.days}일'),
    ];
    // 성분은 카탈로그(함량 포함)를 먼저, 없으면 처방에 담긴 값.
    final ingredients = info != null && info.ingredients.isNotEmpty
        ? info.ingredients.map((item) => item.label).join('\n')
        : drug.ingredients;
    final drugRows = [
      if (drug.content case final content?) ...[
        if (drug.ingredients case final capturedIngredients?)
          ('성분명', capturedIngredients),
        ('함량', content),
      ] else if (ingredients != null)
        ('성분과 함량', ingredients),
      if (drug.formula case final formula?) ('성상', formula),
      if (drug.drugCode case final drugCode?) ('보험 약품코드', drugCode),
      if (drug.atcCode case final atcCode?) ('WHO-ATC 코드', atcCode),
      if (info?.className != null) ('효능 분류', info!.className!),
      if (info?.company != null) ('제조사', info!.company!),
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
                // 카탈로그와 연결된 약이면 낱알 사진(앞뒷면), 아니면 알약 아이콘(11/27).
                if (seq != null)
                  _PillPhoto(url: info?.imageUrl)
                else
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
                      if (info?.etcOtc case final etcOtc?) _Tag(etcOtc),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 판매 중이 아니면 사실만 알린다. 판매 중이면 두지 않는다(11/27).
          if (info != null &&
              !info.saleStatusNormal &&
              info.saleStatusLabel != null) ...[
            const SizedBox(height: AppSpacing.s8),
            _SaleStatusLine(label: info.saleStatusLabel!),
          ],
          if (doseRows.isNotEmpty) _Section(title: '복용 정보', rows: doseRows),
          if (drugRows.isNotEmpty) _Section(title: '약품 정보', rows: drugRows),
          _Section(title: '처방과 조제 정보', rows: placeRows),
          const SizedBox(height: AppSpacing.s20),
          // 카탈로그와 연결된 약이면 DUR(「약사에게 확인할 항목」)을 붙인다.
          // 연결이 안 된 약은 DUR이 「없다」가 아니라 「확인하지 못했다」고 알린다.
          switch ((seq, catalog)) {
            (null, _) => Text(
              '이 약은 약 정보와 연결되지 않아 DUR 주의사항을 확인하지 못했어요. 궁금한 점은 약사에게 확인하세요.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            (_, AsyncData(:final value)) => DurSection(drug: value),
            (final String seq, AsyncError(:final error)) => CatalogLoadFailed(
              error: error,
              onRetry: () => ref.invalidate(catalogDrugProvider(seq)),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(AppSpacing.s16),
              child: Center(child: CircularProgressIndicator()),
            ),
          },
        ],
      ),
    );
  }
}

/// 식약처 낱알 사진은 앞면과 뒷면이 가로로 붙어 있어 2:1로 보인다. 없거나 못 받으면 알약 아이콘 자리.
class _PillPhoto extends StatelessWidget {
  const _PillPhoto({required this.url});

  final String? url;

  static const _size = Size(104, 52);

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: _size.width,
      height: _size.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: const PillMark(),
    );
    if (url == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Image.network(
        url!,
        width: _size.width,
        height: _size.height,
        fit: BoxFit.cover,
        semanticLabel: '낱알 사진',
        errorBuilder: (context, error, stackTrace) => placeholder,
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primaryTint,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// 「판매 중단으로 등록된 약이에요」. 색만이 아니라 아이콘과 문구로 알린다.
class _SaleStatusLine extends StatelessWidget {
  const _SaleStatusLine({required this.label});

  final String label;

  /// 받침이 있으면 「으로」, 없거나 ㄹ 받침이면 「로」.
  static String _withRo(String word) {
    final last = word.runes.last;
    if (last < 0xAC00 || last > 0xD7A3) return '$word(으)로';
    final jong = (last - 0xAC00) % 28;
    return jong == 0 || jong == 8 ? '$word로' : '$word으로';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF0F2),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        spacing: AppSpacing.s8,
        children: [
          const Icon(
            Icons.info_outline,
            size: 18,
            color: AppColors.textSecondary,
          ),
          Expanded(
            child: Text(
              '${_withRo(label)} 등록된 약이에요',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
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
