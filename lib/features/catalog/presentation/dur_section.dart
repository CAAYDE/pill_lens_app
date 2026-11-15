// 1-1-3 약 상세의 「약사에게 확인할 항목」, 1-1-3-2 DUR 등록 정보 없음
// 안전 규칙 4: 제목은 「약사에게 확인할 항목」, 사실만 보이고 복용 중단이나 변경을 권하지 않는다.
// 안전 규칙 5: DUR이 없을 때도 「안전」으로 읽히지 않게 「등록된 DUR 주의사항이 없습니다」라고만 쓴다.
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/catalog_models.dart';
import 'dur_detail_page.dart';

const durSource = '출처: 식약처 DUR';

class DurSection extends StatelessWidget {
  const DurSection({super.key, required this.drug, this.footnote});

  final CatalogDrug drug;

  /// 아래쪽에 덧붙일 안내(촬영 결과라면 「모르는 약은 같이 찍힌 약 확인에서 빠졌어요」 같은 것).
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final hasDur = drug.dur.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            '약사에게 확인할 항목',
            style: textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: hasDur ? AppColors.caution : AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        if (hasDur) ...[
          Text(
            '항목을 누르면 자세한 설명을 볼 수 있어요.\n복용 여부는 약사나 의사에게 확인하세요.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.s16),
          for (final info in drug.dur) ...[
            DurButton(
              info: info,
              onTap: () => openDurDetail(context, drug: drug, info: info),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
        ] else
          const NoDurBox(),
        const SizedBox(height: AppSpacing.s8),
        if (footnote != null) Text(footnote!, style: muted),
        Text(durSource, style: muted),
      ],
    );
  }
}

/// DUR 종류 하나. 주황 테두리와 글자, 화살표로 누를 수 있다는 걸 함께 알린다(색만으로 구분하지 않음).
class DurButton extends StatelessWidget {
  const DurButton({super.key, required this.info, required this.onTap});

  final DurInfo info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.bgSurface,
        foregroundColor: AppColors.caution,
        side: const BorderSide(color: AppColors.caution, width: 1.5),
        minimumSize: const Size.fromHeight(52),
      ),
      // 「›」 글자는 글꼴에 없어 아이콘으로 그린다.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(info.title, semanticsLabel: '${info.title} 자세히 보기'),
          const Icon(Icons.chevron_right, size: 20),
        ],
      ),
    );
  }
}

/// 1-1-3-2. 등록된 DUR이 없을 때.
class NoDurBox extends StatelessWidget {
  const NoDurBox({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgPage,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s4,
        children: [
          Text('등록된 DUR 주의사항이 없습니다', style: textTheme.labelMedium),
          Text(
            '식약처 DUR에 이 약으로 등록된 주의 정보가 없다는 뜻이에요. '
            '궁금한 점은 약사에게 확인하세요.',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
