// 화면 1-1-3-1 DUR 상세 팝업, 1-1-3-1-b 병용금기 (11/9 회의로 팝업을 되살림)
// 서버가 준 식약처 원문을 그대로 보인다. 개인 상황을 반영한 판단은 하지 않는다(안전 규칙 4).
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/catalog_models.dart';
import 'dur_section.dart';

Future<void> openDurDetail(
  BuildContext context, {
  required CatalogDrug drug,
  required DurInfo info,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (context) => DurDetailPage(drug: drug, info: info),
  ),
);

class DurDetailPage extends StatelessWidget {
  const DurDetailPage({super.key, required this.drug, required this.info});

  final CatalogDrug drug;
  final DurInfo info;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final strength = drug.strengthLine;
    final isCombination = info.type == DurType.combination;

    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: AppBar(
        backgroundColor: AppColors.bgPage,
        surfaceTintColor: Colors.transparent,
        // 닫기는 다른 화면의 뒤로 가기처럼 왼쪽 위에 둔다(11/25).
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.s8),
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              minimumSize: const Size(44, 44),
            ),
            child: const Text('닫기'),
          ),
        ),
        titleSpacing: 0,
        title: Text('DUR 상세 정보', style: textTheme.titleMedium),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s20,
            AppSpacing.s12,
            AppSpacing.s20,
            AppSpacing.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                info.title,
                style: textTheme.headlineSmall?.copyWith(
                  color: AppColors.caution,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text([drug.name, ?strength].join(' '), style: muted),
              const SizedBox(height: AppSpacing.s20),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s20),
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.s12,
                  children: [
                    Text(
                      isCombination ? '같이 먹으면 안 되는 성분' : '등록된 상세 설명',
                      style: textTheme.labelMedium,
                    ),
                    if (isCombination)
                      for (final partner in info.partners)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              partner.ingredient,
                              style: textTheme.bodyMedium,
                            ),
                            if (partner.reason != null)
                              Text(
                                partner.reason!,
                                style: textTheme.bodyMedium,
                              ),
                          ],
                        )
                    else
                      Text(
                        info.detail ?? '등록된 상세 설명이 없어요.',
                        style: textTheme.bodyMedium,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Text('약사나 의사에게 확인하세요', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.s8),
              Text(
                '개인 상황을 반영하지 않은 일반 안내예요.\n복용 여부는 약사나 의사에게 확인하세요.',
                style: muted,
              ),
              const SizedBox(height: AppSpacing.s16),
              Text(durSource, style: muted),
            ],
          ),
        ),
      ),
    );
  }
}
