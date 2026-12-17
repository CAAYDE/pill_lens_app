// 같이 찍힌 약 확인(한 사진에 같이 찍힌 약끼리 병용금기 대조, 서버 #91 #95, 10/30 결정)
// 촬영 결과에서 들어간 약 상세(1-1-3)와 후보 약 상세 아래쪽에 붙는다. Figma 1-1-2a-2 「같이 찍힌 약 확인」.
// 안전 규칙 1: 모르는 약은 대조에 넣지 않고, 빠진 개수를 함께 보인다(규칙 5).
// 안전 규칙 3: 고르지 않은 후보는 모두 대조한다. 고른 후보가 있으면 그것만.
// 안전 규칙 4: 사실만 쓴다. 「같이 먹지 마세요」 같은 지시는 하지 않는다.
// 결과가 비어도 「안전」이라 쓰지 않는다. 일반명코드가 없는 약은 대조되지 않는다(#95).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../domain/identify_models.dart';
import 'capture_providers.dart';

/// 대조에 넣는 약. 확정은 그 약, 후보 확인은 고른 약 하나 또는 후보 모두, 모르는 약은 넣지 않는다.
extension ComparedDrugs on CapturedPill {
  List<CandidateDrug> get comparedDrugs => switch (status) {
    PillStatus.found => [pill.identifiedDrug!],
    PillStatus.candidates => switch (chosenDrug) {
      final chosen? => [chosen],
      null => pill.candidates,
    },
    PillStatus.unknown => const [],
  };
}

/// 대조에 보낼 품목기준코드(중복 없이 정렬). provider 키로 쓰려고 문자열로 묶는다.
String comparedKey(List<CapturedPill> pills) {
  final itemSeqs = {
    for (final pill in pills)
      for (final drug in pill.comparedDrugs) drug.itemSeq,
  }.toList()..sort();
  return itemSeqs.join(',');
}

String _pairKey(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

/// 같이 찍힌 약끼리 대조한 결과(병용금기 쌍). 키는 [comparedKey].
/// 결과 화면이 미리 불러 두고, 약 상세에서 같은 값을 쓴다.
final sameShotPairsProvider = FutureProvider.autoDispose
    .family<Set<String>, String>((ref, key) async {
      final itemSeqs = key.isEmpty ? const <String>[] : key.split(',');
      // 서버는 1~200개를 받는다. 두 개보다 적으면 대조할 짝이 없다.
      if (itemSeqs.length < 2) return const {};
      final pairs = await ref
          .watch(combinationRepositoryProvider)
          .checkTogether(itemSeqs.take(200).toList());
      return {for (final (a, b) in pairs) _pairKey(a, b)};
    }, retry: (retryCount, error) => null);

/// 병용금기로 걸린 같이 찍힌 다른 알약의 약.
class SameShotPartner {
  const SameShotPartner({
    required this.number,
    required this.name,
    required this.candidate,
  });

  final int number;
  final String name;

  /// 상대 알약이 아직 후보 중 하나로 정해지지 않았는지.
  final bool candidate;

  String get label => candidate ? '$number번 알약 후보 $name' : '$number번 $name';
}

/// [number]번 알약의 [itemSeq]와 병용금기로 걸린 다른 알약의 약. 같은 알약의 다른 후보끼리는 보지 않는다.
List<SameShotPartner> sameShotPartners(
  List<CapturedPill> pills,
  Set<String> pairs, {
  required int number,
  required String itemSeq,
}) => [
  for (final other in pills)
    if (other.number != number)
      for (final drug in other.comparedDrugs)
        if (drug.itemSeq != itemSeq &&
            pairs.contains(_pairKey(itemSeq, drug.itemSeq)))
          SameShotPartner(
            number: other.number,
            name: drug.name,
            candidate:
                other.status == PillStatus.candidates &&
                other.chosenDrug == null,
          ),
];

/// [number]번 알약이 같이 찍힌 다른 알약과 병용금기로 걸렸는지. 결과 카드 태그(12/14 지호)에 쓴다.
bool hasSameShotCombination(
  List<CapturedPill> pills,
  Set<String> pairs,
  int number,
) {
  final pill = pills.where((p) => p.number == number).firstOrNull;
  if (pill == null) return false;
  return pill.comparedDrugs.any(
    (drug) => sameShotPartners(
      pills,
      pairs,
      number: number,
      itemSeq: drug.itemSeq,
    ).isNotEmpty,
  );
}

/// 결과 카드의 작은 「병용금기」 태그. 주황 테두리, 경고 아이콘, 글자를 함께 쓴다(색만으로 구분하지 않음).
class CombinationTag extends StatelessWidget {
  const CombinationTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cautionBg,
        border: Border.all(color: AppColors.caution),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppColors.caution,
          ),
          Text(
            '병용금기',
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(fontSize: 14, color: AppColors.caution),
          ),
        ],
      ),
    );
  }
}

/// 약 상세 아래쪽 「같이 찍힌 약 확인」.
class SameShotCheckSection extends ConsumerWidget {
  const SameShotCheckSection({
    super.key,
    required this.number,
    required this.itemSeq,
  });

  /// 이 약이 있는 알약 번호(1부터).
  final int number;
  final String itemSeq;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pills = ref.watch(captureSessionProvider.select((s) => s.pills));
    final pill = pills.where((p) => p.number == number).firstOrNull;
    if (pill == null) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final unknown = pills.where((p) => p.status == PillStatus.unknown).length;
    final others = pills.where(
      (p) => p.number != number && p.comparedDrugs.isNotEmpty,
    );
    final compared = pill.comparedDrugs.any((d) => d.itemSeq == itemSeq);
    final isCandidate =
        pill.status == PillStatus.candidates && pill.chosenDrug == null;
    final key = comparedKey(pills);

    final List<Widget> body;
    if (!compared) {
      // 다른 후보를 골랐을 때 고르지 않은 후보를 보는 경우.
      body = [Text('이 후보는 고르지 않아서 같이 찍힌 약 확인에 넣지 않았어요.', style: muted)];
    } else if (others.isEmpty) {
      body = [Text('같이 찍힌 약 중에 이 약과 견줘 볼 약이 없어요.', style: muted)];
    } else {
      body = switch (ref.watch(sameShotPairsProvider(key))) {
        AsyncData(:final value) => _result(
          context,
          sameShotPartners(pills, value, number: number, itemSeq: itemSeq),
          isCandidate: isCandidate,
        ),
        AsyncError() => [
          Text('같이 찍힌 약 확인을 하지 못했어요.', style: textTheme.bodyMedium),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => ref.invalidate(sameShotPairsProvider(key)),
              child: const Text('다시 시도'),
            ),
          ),
        ],
        _ => [
          Row(
            spacing: AppSpacing.s8,
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Text('같이 찍힌 약끼리 확인하는 중이에요', style: muted),
            ],
          ),
        ],
      };
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s8,
      children: [
        Semantics(
          header: true,
          child: Text(
            '같이 찍힌 약 확인',
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        ...body,
        // 안전 규칙 5: 모르는 약이 빠진 것은 결과와 상관없이 늘 알린다.
        if (unknown > 0) Text('모르는 약 $unknown개는 확인에서 빠졌어요.', style: muted),
        Text(combinationSource, style: muted),
      ],
    );
  }

  List<Widget> _result(
    BuildContext context,
    List<SameShotPartner> partners, {
    required bool isCandidate,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    if (partners.isEmpty) {
      return [
        Text('같이 찍힌 약 중에 이 약과 병용금기로 등록된 조합은 없어요.', style: textTheme.bodyMedium),
        Text('병용금기 자료에 성분이 없는 약은 확인되지 않아요.', style: muted),
      ];
    }
    return [
      for (final partner in partners) CombinationChip(text: partner.label),
      Text(
        isCandidate
            ? '이 후보와 병용금기로 등록된 약이 같이 찍혀 있어요.'
            : '이 약과 병용금기로 등록된 약이 같이 찍혀 있어요.',
        style: textTheme.bodyMedium,
      ),
    ];
  }
}

const combinationSource = '출처: 심평원 DUR 병용금기';

/// 걸린 상대 약. 병용금기는 주황 테두리와 경고 아이콘, 「병용금기」 글자를 함께 쓴다(색만으로 구분하지 않음).
/// 같은 성분([CombinationChip.sameIngredient])은 금기로 등록된 것이 아니라서 주황을 쓰지 않는다.
class CombinationChip extends StatelessWidget {
  const CombinationChip({super.key, required this.text, this.caption})
    : _label = '병용금기',
      _icon = Icons.warning_amber_rounded,
      _color = AppColors.caution,
      _background = AppColors.cautionBg;

  const CombinationChip.sameIngredient({
    super.key,
    required this.text,
    this.caption,
  }) : _label = '같은 성분',
       _icon = Icons.info_outline,
       _color = AppColors.primary,
       _background = AppColors.brandSurface;

  final String _label;
  final IconData _icon;
  final Color _color;
  final Color _background;

  final String text;

  /// 상대 약이 있는 곳(기록 상세 2-2-c). 같이 찍힌 약 확인에서는 쓰지 않는다.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      decoration: BoxDecoration(
        color: _background,
        border: Border.all(color: _color),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s8,
        children: [
          Icon(_icon, size: 20, color: _color),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _label,
                  style: textTheme.labelMedium?.copyWith(color: _color),
                ),
                Text(
                  text,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (caption case final caption?)
                  Text(
                    caption,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
