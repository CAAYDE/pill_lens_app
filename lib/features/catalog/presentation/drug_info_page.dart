// 화면 1-1-3 약 상세 (DUR은 「약사에게 확인할 항목」 버튼, 누르면 1-1-3-1 팝업), 1-1-3-2 DUR 없음
// 품목기준코드(itemSeq)로 카탈로그 API를 부른다. 처방 약(1-2-A, 09-A)과 촬영 결과가 같이 쓴다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_header.dart';
import '../../prescription/presentation/prescription_list_view.dart';
import '../domain/catalog_models.dart';
import 'catalog_providers.dart';
import 'dur_section.dart';

class DrugInfoPage extends ConsumerWidget {
  const DrugInfoPage({super.key, required this.itemSeq, this.footer});

  final String itemSeq;

  /// 맨 아래에 덧붙일 묶음. 촬영 결과에서 들어오면 「같이 찍힌 약 확인」.
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drug = ref.watch(catalogDrugProvider(itemSeq));
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '약품 상세 정보'),
      body: switch (drug) {
        AsyncData(:final value) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s20,
            AppSpacing.s12,
            AppSpacing.s20,
            AppSpacing.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.s24,
            children: [
              DrugSummaryCard(drug: value),
              DrugFacts(drug: value),
              const Divider(height: 1, color: AppColors.lineDefault),
              DurSection(drug: value),
              if (footer case final footer?) ...[
                const Divider(height: 1, color: AppColors.lineDefault),
                footer,
              ],
            ],
          ),
        ),
        AsyncError(:final error) => CatalogLoadFailed(
          error: error,
          onRetry: () => ref.invalidate(catalogDrugProvider(itemSeq)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// 사진, 제품명(24 이상), 함량, 전문/일반 태그, 판매 상태 태그.
class DrugSummaryCard extends StatelessWidget {
  const DrugSummaryCard({super.key, required this.drug});

  final CatalogDrug drug;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final strength = drug.strengthLine;
    final tags = [
      ?drug.etcOtc,
      if (!drug.saleStatusNormal) ?drug.saleStatusLabel,
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s16,
        children: [
          _DrugImage(url: drug.imageUrl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s4,
              children: [
                Text(drug.name, style: AppTextStyles.pillName),
                if (strength != null)
                  Text(
                    strength,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.s8,
                    runSpacing: AppSpacing.s4,
                    children: [for (final tag in tags) _Tag(tag)],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrugImage extends StatelessWidget {
  const _DrugImage({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const size = 56.0;
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const PillMark(),
    );
    if (url == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Image.network(
        url!,
        width: size,
        height: size,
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

/// 「약품 정보」 표. 효능 분류, 성분과 함량, 제조사.
class DrugFacts extends StatelessWidget {
  const DrugFacts({super.key, required this.drug});

  final CatalogDrug drug;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rows = [
      if (drug.className != null) ('효능 분류', drug.className!),
      if (drug.ingredients.isNotEmpty)
        ('성분과 함량', drug.ingredients.map((item) => item.label).join('\n')),
      if (drug.company != null) ('제조사', drug.company!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(
          header: true,
          child: Text(
            '약품 정보',
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        for (final (label, value) in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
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
    );
  }
}

/// 약 정보를 못 가져왔을 때. DUR이 「없다」로 읽히지 않게 가져오지 못했다고만 알린다.
class CatalogLoadFailed extends StatelessWidget {
  const CatalogLoadFailed({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final notFound =
        error is ApiException &&
        (error as ApiException).code == ApiErrorCode.catalogNotFound;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            notFound
                ? '약 정보를 찾지 못했어요. DUR 주의사항도 확인하지 못했어요.'
                : '약 정보를 불러오지 못했어요. DUR 주의사항도 확인하지 못했어요.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!notFound && onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
