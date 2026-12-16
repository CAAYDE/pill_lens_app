// 화면 07-D 간편인증 실패, 09 처방 내역 확인(약 목록, 상세와 빼기, 09-B 합침), 09-C 약 빼기 확인, 10 촬영 안내
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_confirm_dialog.dart';
import '../../../../core/widgets/app_error_text.dart';
import '../../../../core/widgets/app_header.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/manual_registration.dart';
import '../../domain/prescription_models.dart';
import '../duplicate_drugs_dialog.dart';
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
      // 인증 요청을 보낼 때 네트워크가 끊겨 있어도 이 화면으로 온다(12/16 지호, M20 확인).
      description:
          '인증 시간이 만료되었거나 입력한 정보가 맞지 않을 수 있어요.\n'
          '네트워크 연결도 확인해 주세요.',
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
              AppButton(
                label: '처방전 사진 찍기',
                kind: AppButtonKind.secondary,
                onPressed: () =>
                    switchEasyAuthTo(context, ref, Routes.prescriptionPhoto),
              ),
              AppButton(
                label: '약품명 직접 입력',
                kind: AppButtonKind.secondary,
                onPressed: () =>
                    switchEasyAuthTo(context, ref, Routes.drugSearch),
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

/// 09-E를 거친 저장할 처방과, 겹쳐서 뺀 약.
typedef _CheckedResults = ({
  List<Prescription> results,
  List<SkippedDrug> skipped,
});

/// 09. 불러오거나 직접 입력한 처방을 확인하고 「확인하고 다음으로」에서 서버에 저장한다(백엔드 #99).
///
/// 저장에 성공한 뒤에만 다음 화면으로 간다. 실패하면 이 화면에 그대로 두어 확인한 내용을 잃지 않는다.
/// 먼저 넘기고 뒤에서 저장하는 방식은 쓰지 않는다. 그렇게 하면 실패했을 때 사용자는 이미 다른 화면에
/// 있고, 저장 안 된 처방을 저장된 줄 알고 그대로 쓰게 된다.
/// 저장하는 동안 버튼, 빼기, 뒤로 가기를 막는다(직접 입력은 두 번 보내면 두 번 저장됨, #55).
/// 직접 입력은 이미 등록한 약이 있으면 09-E 「이미 추가된 약이 있어요」를 띄우고(12/9 회의, 12/10 지호)
/// 저장 뒤 09-D 처방 등록 완료로 간다. 간편인증은 묻지 않는다.
class ImportReviewPage extends ConsumerStatefulWidget {
  const ImportReviewPage({super.key});

  @override
  ConsumerState<ImportReviewPage> createState() => _ImportReviewPageState();
}

class _ImportReviewPageState extends ConsumerState<ImportReviewPage> {
  bool _saving = false;

  /// 저장 실패 안내. 서버 error.message를 그대로 붙인다.
  String? _error;

  /// 직접 입력이면 09에 들어올 때 서버 처방 목록을 미리 읽어 둔다(09-E 비교용, 12/10 지호 「방법 3」).
  /// 버튼을 누를 때 기다리지 않고 바로 비교할 수 있다. 실패했으면 누를 때 다시 읽는다.
  Future<List<Prescription>>? _registered;

  @override
  void initState() {
    super.initState();
    if (ref.read(prescriptionImportDraftProvider).manual) {
      _registered = _fetchRegistered();
    }
  }

  Future<List<Prescription>> _fetchRegistered() =>
      ref.read(prescriptionRepositoryProvider).fetchPrescriptions()
        // 누르기 전에 실패해도 처리 안 된 오류로 남지 않게 한다. 누를 때 await하면 오류를 받는다.
        ..ignore();

  Future<void> _confirm() async {
    if (_saving) return;
    final draft = ref.read(prescriptionImportDraftProvider);
    if (draft.manual && draft.results.isEmpty) {
      // 09-B에서 모두 뺐으면 등록할 것이 없어 05-C로 돌아간다.
      Navigator.maybePop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // 간편인증은 겹친 약을 묻지 않는다(12/10 지호). 잘못 들어온 약은 09에서 사용자가 직접 뺀다.
      if (!draft.manual) {
        await _saveImported(draft);
        return;
      }
      final checked = await _checkDuplicates(draft);
      if (checked == null) {
        // 09-E에서 취소. 아무것도 저장하지 않고 이 화면에 머문다.
        if (mounted) setState(() => _saving = false);
        return;
      }
      await _saveManual(draft, checked);
    } on ApiException catch (error) {
      // 어떤 코드든 이 화면에 머물러 다시 누를 수 있게 한다. 토큰 만료(COMMON_UNAUTHORIZED)는
      // 인터셉터가 refresh하고, 그래도 안 되면 로그아웃시켜 01로 보낸다.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '처방을 저장하지 못했어요.\n${error.message}';
      });
    }
  }

  /// 이미 저장된 처방과 겹치는 약을 찾아 09-E로 묻는다. 저장할 처방과 뺀 약을 돌려준다.
  /// 겹친 약이 없거나 「그대로 저장」이면 그대로, 취소하면 null.
  ///
  /// 비교 목록은 09에 들어올 때 서버에서 미리 읽은 것을 쓴다. 홈에서 들고 있는 목록은 언제 읽었는지
  /// 알 수 없어 쓰지 않는다. 서버는 중복을 확인하지 않아(#55) 여기서 막아야 한다.
  Future<_CheckedResults?> _checkDuplicates(
    PrescriptionImportDraft draft,
  ) async {
    final List<Prescription> registered;
    try {
      registered = await (_registered ??= _fetchRegistered());
    } on ApiException {
      // 미리 읽기가 실패했으면 다음에 누를 때 다시 읽는다.
      _registered = null;
      rethrow;
    }
    final duplicates = findDuplicateDrugs(
      draft.results,
      registered: registered,
    );
    if (duplicates.isEmpty) {
      return (results: draft.results, skipped: const <SkippedDrug>[]);
    }
    if (!mounted) return null;
    // 묻는 동안은 저장 중이 아니다. 버튼의 로딩 표시를 끄고, 답을 받은 뒤 다시 켠다.
    setState(() => _saving = false);
    final choice = await showDuplicateDrugsDialog(
      context,
      drugNames: {for (final d in duplicates) d.drug.name}.toList(),
    );
    if (choice == DuplicateDrugsChoice.cancel || !mounted) return null;
    setState(() => _saving = true);
    if (choice == DuplicateDrugsChoice.keep) {
      return (results: draft.results, skipped: const <SkippedDrug>[]);
    }
    return (
      results: withoutDuplicates(draft.results, duplicates),
      skipped: [for (final d in duplicates) d.skipped],
    );
  }

  /// 간편인증. 남긴 처방을 한 번에 보낸다. 서버가 최근 1년 간편인증 처방을 이것으로 바꾼다.
  Future<void> _saveImported(PrescriptionImportDraft draft) async {
    final results = draft.results;
    var saved = const <Prescription>[];
    // 불러온 처방이 없거나 모두 뺐으면 보낼 것이 없다(서버는 빈 요청을 받지 않음).
    // 이때는 저장을 부르지 않으니 서버의 옛 간편인증 처방이 그대로 남는다. 일부만 빼고 저장하면
    // 통째로 바뀌어 뺀 처방이 사라지는 것과 결과가 다르다(devlog 2026-12-02 「열린 질문」).
    if (results.isNotEmpty) {
      saved = await ref
          .read(prescriptionRepositoryProvider)
          .savePrescriptions(results);
      // 다시 저장하면 id가 바뀌므로 목록을 새로 읽는다.
      ref.invalidate(prescriptionsProvider);
    }
    if (!mounted) return;
    final flow = ref.read(prescriptionImportDraftProvider.notifier);
    if (draft.fromOnboarding) {
      flow.saved(saved);
      context.goNamed(Routes.shootingGuide);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    leaveEasyAuth(context, ref);
    showAppToastOn(
      messenger,
      saved.isEmpty ? '불러온 처방이 없어요' : '처방 ${saved.length}건을 불러왔어요',
    );
  }

  /// 직접 입력. 09-E에서 겹친 약을 뺀 나머지를 처방 1건으로 모아 저장한다.
  Future<void> _saveManual(
    PrescriptionImportDraft draft,
    _CheckedResults checked,
  ) async {
    final repository = ref.read(prescriptionRepositoryProvider);
    final result = mergeManualEntries(
      checked.results,
      source: draft.results.first.source,
      skipped: checked.skipped,
    );
    var added = result.added;
    if (added != null) {
      added = (await repository.savePrescriptions([added])).first;
      ref.invalidate(prescriptionsProvider);
    }
    if (!mounted) return;
    ref.read(prescriptionImportDraftProvider.notifier).clear();
    context.goNamed(
      Routes.prescriptionAdded,
      extra: PrescriptionAddResult(
        source: result.source,
        registeredAt: result.source == PrescriptionSource.photo
            ? result.registeredAt
            : added?.date ?? result.registeredAt,
        added: added,
        skipped: result.skipped,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final results = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.results),
    );
    final manual = ref.watch(
      prescriptionImportDraftProvider.select((draft) => draft.manual),
    );
    final error = _error;
    return PopScope(
      // 저장 중에 나가면 저장 결과를 화면에 보일 수 없어 막는다.
      canPop: !_saving,
      child: Scaffold(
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
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.s12,
                    ),
                    child: AbsorbPointer(
                      // 저장 중에는 빼기를 막아 보낸 내용과 화면이 달라지지 않게 한다.
                      absorbing: _saving,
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
                              manual
                                  ? '추가한 약을 모두 뺐어요.'
                                  : '최근 1년 동안 불러올 처방이 없어요.',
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
                ),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  AppErrorText(error),
                ],
                const SizedBox(height: AppSpacing.s12),
                AppButton(
                  label: '확인하고 다음으로',
                  loading: _saving,
                  onPressed: _confirm,
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
            ),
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
            clipBehavior: Clip.none,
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
          // 빨강(#B42318)은 테두리와 글자에만, 바탕은 흰색(12/9 지호).
          // 주황은 DUR 전용이라 쓰지 않는다.
          OutlinedButton.icon(
            clipBehavior: Clip.none,
            onPressed: onRemove,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: AppColors.bgSurface,
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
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
    // 09에서 서버에 저장한 건수(저장하면 불러온 값은 버리고 건수만 남는다).
    final saved =
        ref.watch(prescriptionImportDraftProvider.select((d) => d.saved)) ??
        (prescriptions: 0, drugs: 0);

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
            message: '불러온 처방 ${saved.prescriptions}건, 약 ${saved.drugs}개',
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
