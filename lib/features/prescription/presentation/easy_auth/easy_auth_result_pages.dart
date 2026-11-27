// 화면 07-D 간편인증 실패, 09 처방 내역 확인(약 목록, 상세와 빼기, 09-B 합침), 09-C 약 빼기 확인, 10 촬영 안내
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/manual_registration.dart';
import '../../domain/prescription_models.dart';
import '../prescription_providers.dart';
import 'easy_auth_flow.dart';
import 'easy_auth_layout.dart';

/// 07-D. 인증을 못 마쳤을 때 다른 등록 방법을 함께 보여 준다.
class EasyAuthFailedPage extends ConsumerWidget {
  const EasyAuthFailedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return EasyAuthLayout(
      headerTitle: '간편인증',
      title: '간편인증을\n완료하지 못했어요',
      description: '인증 시간이 만료되었거나 입력한 정보가 맞지 않을 수 있어요.',
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.brandSurface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.s12,
            children: [
              Text('다른 방법으로도 처방을 등록할 수 있어요', style: textTheme.labelMedium),
              AppButton(
                label: '간편인증 다시 시도',
                // 06 인증 수단 선택으로 돌아간다.
                onPressed: () =>
                    context.pushReplacementNamed(Routes.easyAuthApp),
              ),
              // TODO(05-B, 05-C): 처방전 촬영과 직접 입력 화면이 생기면 연결한다.
              AppButton(
                label: '처방전 사진 찍기',
                kind: AppButtonKind.secondary,
                onPressed: () => showAppToast(context, '준비 중이에요'),
              ),
              AppButton(
                label: '약품명 직접 입력',
                kind: AppButtonKind.secondary,
                onPressed: () => showAppToast(context, '준비 중이에요'),
              ),
              AppButton(
                label: '나중에 하기',
                kind: AppButtonKind.text,
                onPressed: () => leaveEasyAuth(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 09. 불러온 처방을 확인한다. 서버 저장 API가 없어 「확인하고 다음으로」를 누르면 이번 실행 동안만 남는다.
/// 05-C 직접 입력에서 왔으면 이미 등록된 약을 건너뛰고 09-D 처방 등록 완료로 간다.
// TODO(api): 처방 저장 API(#46, #86)가 생기면 여기서 서버로 보낸다.
class ImportReviewPage extends ConsumerWidget {
  const ImportReviewPage({super.key});

  Future<void> _confirmManual(BuildContext context, WidgetRef ref) async {
    final draft = ref.read(prescriptionImportDraftProvider);
    if (draft.results.isEmpty) {
      // 09-B에서 모두 뺐으면 등록할 것이 없어 05-C로 돌아간다.
      Navigator.maybePop(context);
      return;
    }
    List<Prescription> registered;
    try {
      registered = await ref.read(prescriptionsProvider.future);
    } on Object {
      registered = ref.read(sessionPrescriptionsProvider);
    }
    if (!context.mounted) return;
    final result = registerSkippingDuplicates(
      draft.results,
      registered: registered,
    );
    final added = result.added;
    if (added != null) {
      ref.read(sessionPrescriptionsProvider.notifier).addAll([added]);
    }
    ref.read(prescriptionImportDraftProvider.notifier).clear();
    context.goNamed(Routes.prescriptionAdded, extra: result);
  }

  void _confirm(BuildContext context, WidgetRef ref) {
    final draft = ref.read(prescriptionImportDraftProvider);
    if (draft.manual) {
      _confirmManual(context, ref);
      return;
    }
    ref.read(sessionPrescriptionsProvider.notifier).addAll(draft.results);
    if (draft.fromOnboarding) {
      context.goNamed(Routes.shootingGuide);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final count = draft.results.length;
    leaveEasyAuth(context, ref);
    showAppToastOn(messenger, count == 0 ? '불러온 처방이 없어요' : '처방 $count건을 불러왔어요');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final results = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.results),
    );
    final manual = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.manual),
    );
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '처방 내역 확인'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s16,
                    children: [
                      Text(
                        manual ? '추가한 약을 확인해 주세요' : '불러온 처방을 확인해 주세요',
                        style: textTheme.headlineSmall,
                      ),
                      if (results.isEmpty)
                        Text(
                          manual ? '추가한 약을 모두 뺐어요.' : '최근 1년 동안 불러올 처방이 없어요.',
                          style: muted,
                        )
                      else
                        // 목록은 늘 최신순이라 정렬 표시는 두지 않는다(11/25).
                        for (final item in results)
                          _ReviewCard(prescription: item),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              AppButton(
                label: '확인하고 다음으로',
                onPressed: () => _confirm(context, ref),
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}

/// 09 카드. 약 목록을 카드 안에 바로 펼치고, 상세와 빼기도 그 자리에서 한다(11/25, 옛 09-B를 합침).
/// 잘못 읽은 약은 「빼기」만 한다(고치기 없음, 10/30).
class _ReviewCard extends ConsumerWidget {
  const _ReviewCard({required this.prescription});

  final Prescription prescription;

  Future<void> _remove(BuildContext context, WidgetRef ref, int index) async {
    final drug = prescription.drugs[index];
    final confirmed = await showAppConfirmDialog(
      context,
      title: '이 약을 뺄까요?',
      message:
          '${drug.name}이 이 처방에서 빠져요. '
          '빠진 약은 처방전 촬영이나 직접 입력으로 다시 추가할 수 있어요.',
      confirmLabel: '빼기',
    );
    if (!confirmed || !context.mounted) return;
    // 약이 하나도 안 남으면 처방 카드도 목록에서 빠진다.
    ref
        .read(prescriptionImportDraftProvider.notifier)
        .removeDrug(prescription.id, index);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final place = prescription.placeLine;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s16,
        AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDotDate(prescription.date),
                  style: textTheme.labelMedium,
                ),
              ),
              Text('약 ${prescription.drugs.length}개', style: muted),
            ],
          ),
          if (place != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(place, style: muted),
          ],
          const SizedBox(height: AppSpacing.s12),
          for (final (index, drug) in prescription.drugs.indexed) ...[
            const Divider(height: 1, color: AppColors.lineDefault),
            _RemovableDrugRow(
              drug: drug,
              onRemove: () => _remove(context, ref, index),
              onDetail: () => context.pushNamed(
                Routes.drugDetail,
                pathParameters: {'id': prescription.id, 'index': '$index'},
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 약 줄. 줄 전체가 아니라 「상세」 버튼으로 약 상세에 간다(상세를 볼 수 있다는 게 보이게, 11/25).
class _RemovableDrugRow extends StatelessWidget {
  const _RemovableDrugRow({
    required this.drug,
    required this.onRemove,
    required this.onDetail,
  });

  final PrescribedDrug drug;
  final VoidCallback onRemove;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final buttonText = textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
    );
    final dose = drug.doseLine;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s12),
      child: Row(
        spacing: AppSpacing.s8,
        children: [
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
          OutlinedButton(
            onPressed: onDetail,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.only(left: 12, right: 8),
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.lineInteractive),
              textStyle: buttonText,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Text('상세', semanticsLabel: '${drug.name} 상세'),
                SvgPicture.asset(
                  'assets/icons/chevron_right_18.svg',
                  width: 18,
                  height: 18,
                  colorFilter: const ColorFilter.mode(
                    AppColors.primary,
                    BlendMode.srcIn,
                  ),
                  excludeFromSemantics: true,
                ),
              ],
            ),
          ),
          // 테두리 없이 꽉 찬 빨강(#B42318, 11/25). 주황은 DUR 전용이라 쓰지 않는다.
          FilledButton.icon(
            onPressed: onRemove,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onBrand,
              textStyle: buttonText,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text('빼기', semanticsLabel: '${drug.name} 빼기'),
          ),
        ],
      ),
    );
  }
}

/// 10. 가입 직후 흐름의 마지막. 불러온 처방을 요약하고 홈으로 보낸다.
class ShootingGuidePage extends ConsumerWidget {
  const ShootingGuidePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final results = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.results),
    );
    final drugCount = results.fold<int>(
      0,
      (sum, item) => sum + item.drugs.length,
    );

    void goHome() {
      ref.read(prescriptionImportDraftProvider.notifier).clear();
      context.goNamed(Routes.home);
    }

    Widget check(String text) => Row(
      spacing: AppSpacing.s8,
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 18,
          color: AppColors.primaryPressed,
        ),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.primaryPressed,
            ),
          ),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goHome();
      },
      child: EasyAuthLayout(
        headerTitle: '이제 촬영하러 가볼까요?',
        title: '처방 정보가 준비되었어요',
        description: '불러온 처방 정보를 바탕으로\n알약 식별 후보를 좁혀볼까요?',
        bottom: [
          AppButton(label: '홈에서 촬영 시작하기', onPressed: goHome),
          const SizedBox(height: AppSpacing.s12),
          Text(
            '처방 정보는 홈에서 다시 확인할 수 있어요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        children: [
          ServiceInfoBox(
            title: '내가 먹는 약! 한눈에',
            message: '불러온 처방 ${results.length}건, 약 $drugCount개',
            children: [
              check('불러온 처방 정보로 알약 식별 후보를 좁혀요'),
              check('홈에서 바로 촬영을 시작할 수 있어요'),
            ],
          ),
        ],
      ),
    );
  }
}
