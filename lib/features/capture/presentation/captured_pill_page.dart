// 화면 1-1-2a 후보 목록, 1-1-2a-1 후보 고르기, 1-1-2b 모르는 약(1-1-2c 이 알만 다시 찍기로 이어짐)
// 안전 규칙 3: 후보를 하나로 단정하지 않는다. 고르지 않고 모두 남겨 두는 것이 기본이다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/drug_info_page.dart';
import '../domain/identify_models.dart';
import 'capture_providers.dart';
import 'detection_page.dart';
import 'widgets/capture_layout.dart';
import 'widgets/dashed_border.dart';
import 'widgets/pill_photo.dart';

class CapturedPillPage extends ConsumerWidget {
  const CapturedPillPage({super.key, required this.number});

  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pill = ref.watch(
      captureSessionProvider.select((s) => s.pillAt(number)),
    );
    if (pill == null) return const NoCaptureResult();
    return switch (pill.status) {
      PillStatus.candidates => _CandidatesView(pill: pill),
      PillStatus.unknown => _UnknownView(pill: pill),
      // 결과 카드는 확정 약을 바로 약 상세로 보낸다. 다시 찍어서 확정이 된 경우만 여기로 온다.
      PillStatus.found => DrugInfoPage(
        itemSeq: pill.pill.identifiedDrug!.itemSeq,
      ),
    };
  }
}

class _CandidatesView extends ConsumerStatefulWidget {
  const _CandidatesView({required this.pill});

  final CapturedPill pill;

  @override
  ConsumerState<_CandidatesView> createState() => _CandidatesViewState();
}

class _CandidatesViewState extends ConsumerState<_CandidatesView> {
  /// 1-1-2a-1 고르기 중인지.
  bool _choosing = false;
  String? _selected;

  CapturedPill get pill => widget.pill;

  void _keepAll() {
    ref.read(captureSessionProvider.notifier).choose(pill.number, null);
    Navigator.maybePop(context);
  }

  void _confirmChoice() {
    final selected = _selected;
    if (selected == null) return;
    ref.read(captureSessionProvider.notifier).choose(pill.number, selected);
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final candidates = pill.pill.candidates;
    final count = candidates.length;
    return CaptureLayout(
      headerTitle: '${pill.number}번 알약',
      background: AppColors.bgSurface,
      title: CaptureLayout.plainTitle(
        context,
        _choosing ? '약봉투의 약 이름과 비교해 주세요' : '비슷하게 생긴 후보 $count개를 찾았어요',
      ),
      description: _choosing
          ? '약봉투나 처방전에 적힌 약 이름과 같은 후보를 선택해 주세요.'
          : '겉모습이 비슷해 사진만으로는 하나로 정하기 어려워요. '
                '약봉투나 처방전의 약 이름과 효능을 확인해 주세요.',
      bottom: _choosing
          ? [
              AppButton(
                label: '이 약으로 정하기',
                onPressed: _selected == null ? null : _confirmChoice,
              ),
              AppButton(
                label: '고르지 않고 돌아가기',
                kind: AppButtonKind.text,
                onPressed: () => setState(() => _choosing = false),
              ),
            ]
          : [
              AppButton(label: '후보 $count개 모두 남겨 두기', onPressed: _keepAll),
              AppButton(
                label: '약봉투 보고 고르기',
                kind: AppButtonKind.text,
                onPressed: () => setState(() {
                  _choosing = true;
                  _selected = pill.chosenItemSeq;
                }),
              ),
            ],
      children: [
        _PhotoRow(pill: pill),
        const SizedBox(height: AppSpacing.s20),
        Text(
          '후보 $count개',
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s12),
        for (final drug in candidates) ...[
          _CandidateTile(
            drug: drug,
            choosing: _choosing,
            selected: _selected == drug.itemSeq,
            onTap: _choosing
                ? () => setState(() => _selected = drug.itemSeq)
                : () => context.pushNamed(
                    Routes.drugInfo,
                    pathParameters: {'itemSeq': drug.itemSeq},
                  ),
          ),
          const SizedBox(height: AppSpacing.s12),
        ],
      ],
    );
  }
}

/// 사진 속 그 알약(Figma의 각인, 색, 크기 상자 자리. 그 정보는 API에 없어 사진으로 대신).
class _PhotoRow extends StatelessWidget {
  const _PhotoRow({required this.pill});

  final CapturedPill pill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.bgPage,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        spacing: AppSpacing.s12,
        children: [
          PillCrop(photo: pill.photo, box: pill.pill.box, size: 56),
          Expanded(
            child: Text(
              '사진 속 ${pill.number}번 알약',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _CandidateTile extends ConsumerWidget {
  const _CandidateTile({
    required this.drug,
    required this.choosing,
    required this.selected,
    required this.onTap,
  });

  final CandidateDrug drug;
  final bool choosing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    // 효능 분류는 검색 결과 형식에 없어 약 상세에서 가져온다. 오기 전에는 성분을 보인다.
    final className = ref
        .watch(catalogDrugProvider(drug.itemSeq))
        .value
        ?.className;
    final subtitle = className != null
        ? '효능: $className'
        : drug.ingredients.isEmpty
        ? drug.formLabel
        : drug.ingredients.join(', ');
    final radius = BorderRadius.circular(AppRadius.lg);
    return Semantics(
      selected: choosing ? selected : null,
      child: Material(
        color: AppColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.lineDefault,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s16),
            child: Row(
              spacing: AppSpacing.s12,
              children: [
                _DrugThumb(url: drug.imageUrl),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(drug.name, style: textTheme.titleMedium),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      if (drug.printLine != null)
                        Text(
                          drug.printLine!,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (choosing)
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: AppColors.primary,
                  )
                else
                  const Icon(Icons.chevron_right, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DrugThumb extends StatelessWidget {
  const _DrugThumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    const placeholder = Icon(
      Icons.medication_outlined,
      color: AppColors.iconMuted,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: AppColors.bgPage,
          child: url == null
              ? placeholder
              : Image.network(
                  url!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => placeholder,
                ),
        ),
      ),
    );
  }
}

class _UnknownView extends StatelessWidget {
  const _UnknownView({required this.pill});

  final CapturedPill pill;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final notInPrescription =
        pill.pill.verdict == IdentifyVerdict.notInPrescription;
    return CaptureLayout(
      headerTitle: '${pill.number}번 알약',
      bottom: [
        AppButton(
          label: '이 알만 다시 찍기',
          onPressed: () =>
              context.pushNamed(Routes.capture, extra: pill.number),
        ),
        AppButton(
          label: '모르는 채로 두고 결과로 돌아가기',
          kind: AppButtonKind.text,
          onPressed: () => Navigator.maybePop(context),
        ),
      ],
      children: [
        DashedBorder(
          radius: AppRadius.lg,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s24),
            child: Column(
              spacing: AppSpacing.s8,
              children: [
                PillCrop(photo: pill.photo, box: pill.pill.box, size: 96),
                Text(
                  '모르는 약',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s20),
        Text(
          notInPrescription ? '처방에 없는 약일 수 있어요' : '이 알약은 무엇인지 모르겠어요',
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          notInPrescription
              ? '내 처방 약 중에는 닮은 약이 없었어요. 사진이 흐리면 처방 약도 이렇게 나올 수 있어요. '
                    '이 알약은 같이 찍힌 약 확인에도 넣지 않았어요.'
              : '확실하지 않은 약은 짐작해서 알려드리지 않아요. '
                    '이 알약은 같이 찍힌 약 확인에도 넣지 않았어요.',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.s20),
        const CaptureNote(
          '흔들림, 빛 반사, 가려진 각인 때문일 수 있어요. 각인 면을 위로 놓고 다시 찍어 보세요.',
          center: false,
        ),
      ],
    );
  }
}
