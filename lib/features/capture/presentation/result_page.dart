// 화면 1-1-2 식별 결과(1-1-2e 모두 모르는 약, 1-1-2f 모두 찾음, 1-1-2h 후보를 고른 뒤), 1-1-2g 끝내기 확인
// 안전 규칙 5: 위쪽 요약에 「모르는 약 K개는 같이 찍힌 약 확인에서 빠졌어요」를 빼지 않는다.
// 안전 규칙 2: 모르는 약이 있으면 「이상 없음」 같은 말을 쓰지 않는다. DUR 내용은 약 상세(1-1-3)에서만.
// 다만 같이 찍힌 약끼리 병용금기가 걸리면 카드에 「병용금기」 태그만 붙인다(12/14 지호, 들어가 보지 않으면 놓쳐서).
// 「기록에 저장」과 1-1-4 저장 완료 시트는 save_record.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../domain/identify_models.dart';
import 'capture_providers.dart';
import 'detection_page.dart';
import 'same_shot_check.dart';
import 'save_record.dart';
import 'widgets/capture_layout.dart';
import 'widgets/dashed_border.dart';
import 'widgets/pill_photo.dart';

class CaptureResultPage extends ConsumerWidget {
  const CaptureResultPage({super.key});

  Future<void> _finishWithoutSaving(BuildContext context, WidgetRef ref) async {
    // 위험 표시(destructive)는 켜지 않는다. 끝내도 서버에서 지워지는 것이 없고(아직 저장 전),
    // 경고 색을 쓰면 「약사에게 확인할 항목」의 주황, 되돌릴 수 없는 탈퇴 같은 진짜 경고가 묻힌다.
    final confirmed = await showAppConfirmDialog(
      context,
      title: '저장하지 않고 끝낼까요?',
      confirmLabel: '끝내기',
    );
    if (!confirmed || !context.mounted) return;
    ref.read(captureSessionProvider.notifier).clear();
    context.goNamed(Routes.home);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pills = ref.watch(captureSessionProvider.select((s) => s.pills));
    if (pills.isEmpty) return const NoCaptureResult();
    // 같이 찍힌 약 확인을 미리 불러 둔다. 약 상세와 카드 태그가 이 결과를 쓴다(same_shot_check.dart).
    final pairs =
        ref.watch(sameShotPairsProvider(comparedKey(pills))).value ??
        const <String>{};

    return CaptureLayout(
      headerTitle: '식별 결과',
      bottom: [
        const SaveRecordButton(),
        AppButton(
          label: '저장하지 않고 끝내기',
          kind: AppButtonKind.text,
          onPressed: () => _finishWithoutSaving(context, ref),
        ),
        // AI 식별은 틀릴 수 있다는 걸 결과마다 알린다(12/5 지호, 문구는 임시).
        const CaptureNote('AI 식별은 틀릴 수 있어요. 약봉투나 약사에게 한 번 더 확인해 주세요.'),
      ],
      children: [
        ResultSummary(pills: pills),
        const SizedBox(height: AppSpacing.s12),
        _StatusChips(pills: pills),
        const SizedBox(height: AppSpacing.s12),
        for (final pill in pills) ...[
          _PillCard(
            pill: pill,
            combination: hasSameShotCombination(pills, pairs, pill.number),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}

/// 「전체 4개 중 3개 식별 / 모르는 약 1개는 같이 찍힌 약 확인에서 빠졌어요」(안전 규칙 5, 12/5 문구)
class ResultSummary extends StatelessWidget {
  const ResultSummary({super.key, required this.pills});

  final List<CapturedPill> pills;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = pills.length;
    final unknown = pills.where((p) => p.status == PillStatus.unknown).length;
    final identified = total - unknown;
    final candidates = pills
        .where((p) => p.status == PillStatus.candidates)
        .length;
    final headline = '전체 $total개 중 $identified개 식별';
    // 「찾았어요」는 확정만 뜻하므로 후보 확인이 남아 있으면 쓰지 않는다.
    // 모르는 약이 있으면 둘째 줄은 언제나 「빠졌어요」 문장이다. 문구를 줄여도 이 줄은 빼지 않는다
    // (안전 규칙 5). 「모두 찾았어요」는 모르는 약과 후보 확인이 둘 다 0일 때만 쓴다(안전 규칙 2).
    final detail = unknown > 0
        ? '모르는 약 $unknown개는 같이 찍힌 약 확인에서 빠졌어요'
        : candidates > 0
        ? '후보 확인 $candidates개는 눌러서 후보를 볼 수 있어요'
        : '모르는 약 없이 모두 찾았어요';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.lineDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s4,
        children: [
          Text(headline, style: textTheme.titleMedium),
          Text(
            detail,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChips extends StatelessWidget {
  const _StatusChips({required this.pills});

  final List<CapturedPill> pills;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: [
        // 「찾았어요」 태그는 화면이 지저분해서 뺐다(12/5 지호). 후보 확인, 모르는 약 태그는 남긴다.
        for (final status in PillStatus.values)
          if (status != PillStatus.found)
            if (pills.where((p) => p.status == status).length case final n
                when n > 0)
              StatusTag(status: status, text: '${status.label} $n'),
      ],
    );
  }
}

/// 「찾았어요」, 「후보 확인」, 「모르는 약」 태그. 모르는 약은 색이 아니라 점선으로도 구분한다.
class StatusTag extends StatelessWidget {
  const StatusTag({super.key, required this.status, String? text})
    : text = text ?? '';

  final PillStatus status;
  final String text;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text.isEmpty ? status.label : text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        fontSize: 14,
        color: status == PillStatus.unknown
            ? AppColors.textSecondary
            : AppColors.textPrimary,
      ),
    );
    const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 3);
    return switch (status) {
      PillStatus.found => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(6),
        ),
        child: label,
      ),
      PillStatus.candidates => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.brandSurface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.lineInteractive),
        ),
        child: label,
      ),
      PillStatus.unknown => DashedBorder(
        radius: 6,
        child: Padding(padding: padding, child: label),
      ),
    };
  }
}

class _PillCard extends StatelessWidget {
  const _PillCard({required this.pill, this.combination = false});

  final CapturedPill pill;

  /// 같이 찍힌 다른 알약과 병용금기로 걸렸는지.
  final bool combination;

  void _open(BuildContext context) {
    final drug = pill.pill.identifiedDrug;
    if (drug != null) {
      context.pushNamed(
        Routes.drugInfo,
        pathParameters: {'itemSeq': drug.itemSeq},
        extra: pill.number,
      );
    } else {
      context.pushNamed(
        Routes.capturedPill,
        pathParameters: {'number': '${pill.number}'},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (title, subtitle, accent) = _texts();
    final content = Padding(
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Row(
        spacing: AppSpacing.s12,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PillCrop(photo: pill.photo, box: pill.pill.box),
              Positioned(
                left: -6,
                top: -6,
                child: PillNumberBadge(number: pill.number),
              ),
            ],
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.pillName.copyWith(
                    color: pill.status == PillStatus.unknown
                        ? AppColors.textSecondary
                        : null,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (accent != null)
                  Text(
                    accent,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                if (combination) ...[
                  const SizedBox(height: AppSpacing.s4),
                  const CombinationTag(),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (pill.status != PillStatus.found) ...[
                StatusTag(status: pill.status),
                const SizedBox(height: AppSpacing.s4),
              ],
              const Icon(Icons.chevron_right, color: AppColors.iconMuted),
            ],
          ),
        ],
      ),
    );

    final radius = BorderRadius.circular(AppRadius.lg);
    final tappable = Material(
      color: pill.status == PillStatus.unknown
          ? Colors.transparent
          : AppColors.bgSurface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => _open(context),
        child: content,
      ),
    );
    return Semantics(
      label:
          '${pill.number}번 알약, ${pill.status.label}'
          '${combination ? ', 같이 찍힌 약과 병용금기' : ''}',
      child: switch (pill.status) {
        PillStatus.unknown => DashedBorder(
          radius: AppRadius.lg,
          color: AppColors.lineInteractive,
          child: tappable,
        ),
        PillStatus.candidates => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.primary, width: 1.5),
          ),
          child: tappable,
        ),
        PillStatus.found => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.lineDefault),
          ),
          child: tappable,
        ),
      },
    );
  }

  /// 제목, 설명, 인디고 강조 줄.
  (String, String?, String?) _texts() {
    switch (pill.status) {
      case PillStatus.found:
        final drug = pill.pill.identifiedDrug!;
        return (drug.name, drug.printLine ?? drug.formLabel, null);
      case PillStatus.candidates:
        final count = pill.pill.candidates.length;
        final chosen = pill.chosenDrug;
        if (chosen != null) {
          // 1-1-2h. 사용자가 약봉투를 보고 고른 약. 고른 사실을 같이 보인다.
          return (chosen.name, '후보 $count개 중 약봉투를 보고 고른 약이에요', '직접 고름');
        }
        // 안전 규칙 3: 점수 높은 후보 이름을 제목에 올리지 않는다.
        return ('비슷한 약 $count개', '하나로 정하지 않았어요', null);
      case PillStatus.unknown:
        return (
          '모르는 약',
          pill.pill.verdict == IdentifyVerdict.notInPrescription
              ? '처방에 없는 약일 수 있어요'
              : '짐작하지 않았어요',
          null,
        );
    }
  }
}
