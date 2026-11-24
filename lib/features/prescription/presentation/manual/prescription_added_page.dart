// 화면 09-D 처방 등록 완료 (직접 입력, 05-C → 09 다음)
// 이미 등록된 약은 다시 넣지 않고 건너뛴 것을 함께 알린다(「이미 등록된 약은 한 번만 남겨요」, 05-M).
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/manual_registration.dart';
import '../prescription_providers.dart';

class PrescriptionAddedPage extends StatelessWidget {
  const PrescriptionAddedPage({super.key, required this.result});

  final PrescriptionAddResult result;

  void _openNow(BuildContext context) {
    final added = result.added;
    context.goNamed(Routes.home);
    if (added != null) {
      context.pushNamed(
        Routes.prescriptionDetail,
        pathParameters: {'id': added.id},
      );
    } else {
      context.goNamed(Routes.records, queryParameters: {'tab': 'prescription'});
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final added = result.addedDrugs;
    final skipped = result.skipped;
    return PopScope(
      // 등록은 끝났으니 뒤로 가서 같은 약을 다시 등록하지 않게 홈으로만 나간다.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.goNamed(Routes.home);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s40,
              AppSpacing.s20,
              AppSpacing.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: AppColors.brandSurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),
                Text(
                  added.isEmpty ? '이미 등록된 약이에요' : '처방을 등록했어요',
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  '${formatKoreanDate(result.registeredAt)} '
                  '${result.source.label}으로 등록',
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.s24),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: AppColors.bgPage,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s8,
                    children: [
                      Text(
                        '새로 추가한 약 ${added.length}개',
                        style: textTheme.labelMedium,
                      ),
                      if (added.isNotEmpty)
                        Text(
                          added.map((drug) => drug.name).join(', '),
                          style: textTheme.bodySmall,
                        ),
                      if (skipped.isNotEmpty) ...[
                        const Divider(height: AppSpacing.s16),
                        Text(
                          '이미 등록된 약 ${skipped.length}개는 건너뛰었어요',
                          style: textTheme.labelMedium,
                        ),
                        for (final item in skipped)
                          Text(
                            '${item.drug.name}, '
                            '${_shortDate(item.registeredIn.date)} '
                            '${item.registeredIn.source.label}으로 등록',
                            style: muted,
                          ),
                      ],
                    ],
                  ),
                ),
                const Spacer(),
                AppButton(label: '바로 확인하기', onPressed: () => _openNow(context)),
                const SizedBox(height: AppSpacing.s12),
                AppButton(
                  label: '돌아가기',
                  kind: AppButtonKind.secondary,
                  onPressed: () => context.goNamed(Routes.home),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 「9월 30일」. 날짜가 없으면 「날짜 없이」.
  static String _shortDate(DateTime? date) =>
      date == null ? '날짜 없이' : '${date.month}월 ${date.day}일';
}
