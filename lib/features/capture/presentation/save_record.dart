// 1-1-2 「기록에 저장」과 1-1-4 저장 완료 시트(복용 기록 저장 API, 백엔드 #102).
// 확인한 약(찾았어요, 후보 중 고른 약)의 코드만 저장한다. 모르는 약, 고르지 않은 후보는 저장하지 않는다.
// 사진은 앱이 다시 보내지 않고, 서버가 식별할 때 잠시 보관한 것에 연결할 ID와 알약 번호만 보낸다(학습용, #112).
// 고르지 않은 후보를 점수 높은 약으로 채워 넣지 않는다. 사용자가 고르지 않은 약을 기록에 넣으면
// 추측을 사실처럼 남기는 것이다(안전 규칙 1, 3).
// 안전 규칙 5: 저장되지 않은 알약이 있으면 시트에서 개수를 함께 알린다(12/4 지호, 문구는 임시).
// 저장할 약이 없으면 버튼을 누를 때 팝업으로 이유를 알린다(12/5 지호). 버튼을 미리 꺼 두지 않는다.
// 꺼진 버튼은 왜 안 되는지 말해 주지 않아서, 사용자는 앱이 고장 난 줄 안다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_error_text.dart';
import '../../records/presentation/record_providers.dart';
import '../domain/identify_models.dart';
import 'capture_providers.dart';

/// 결과 화면 아래 「기록에 저장」. 저장할 약이 없으면 팝업으로 이유를 알리고 끝낼지 묻는다.
class SaveRecordButton extends ConsumerStatefulWidget {
  const SaveRecordButton({super.key});

  @override
  ConsumerState<SaveRecordButton> createState() => _SaveRecordButtonState();
}

class _SaveRecordButtonState extends ConsumerState<SaveRecordButton> {
  bool _saving = false;

  /// 저장 실패 안내. 서버 error.message를 그대로 붙인다.
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final session = ref.read(captureSessionProvider);
    final pills = session.pills;
    final input = recordInputFrom(pills);
    if (input.drugs.isEmpty) return _explainNothingToSave(pills);
    final takenAt = session.takenAt ?? DateTime.now();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(medicationRecordRepositoryProvider)
          .saveRecord(takenAt: takenAt, input: input);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '기록을 저장하지 못했어요.\n${error.message}';
      });
      return;
    }
    ref.invalidate(medicationRecordsProvider);
    if (!mounted) return;
    setState(() => _saving = false);
    await showSaveDoneSheet(
      context,
      SavedRecordSummary.from(pills, takenAt: takenAt),
    );
    if (!mounted) return;
    ref.read(captureSessionProvider.notifier).clear();
    context.goNamed(Routes.home);
  }

  /// 저장할 약이 없을 때 팝업. 끝내기를 고르면 저장하지 않고 홈으로 간다.
  Future<void> _explainNothingToSave(List<CapturedPill> pills) async {
    final canChoose = pills.any((p) => p.status == PillStatus.candidates);
    final finish = await showAppConfirmDialog(
      context,
      title: '저장할 약이 없어요',
      message: canChoose
          ? '모르는 약은 저장하지 않아요. 후보 확인 약에서 후보를 고르면 그 약을 저장할 수 있어요.'
          : '모르는 약은 저장하지 않아요. 이번 결과는 기록에 남지 않아요.',
      confirmLabel: '끝내기',
      cancelLabel: '돌아가기',
    );
    if (!finish || !mounted) return;
    ref.read(captureSessionProvider.notifier).clear();
    context.goNamed(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s8,
      children: [
        if (error != null) AppErrorText(error),
        AppButton(label: '기록에 저장', loading: _saving, onPressed: _save),
      ],
    );
  }
}

/// 1-1-4 시트에 보일 내용. 저장한 약 이름과 저장하지 않은 알약 수.
class SavedRecordSummary {
  const SavedRecordSummary({
    required this.takenAt,
    required this.savedNames,
    required this.unknownCount,
    required this.unchosenCount,
  });

  factory SavedRecordSummary.from(
    List<CapturedPill> pills, {
    required DateTime takenAt,
  }) => SavedRecordSummary(
    takenAt: takenAt,
    // 같은 약 여러 알은 기록에 한 번만 남으므로(#102) 이름도 한 번만.
    savedNames: {
      for (final pill in pills)
        if ((pill.pill.identifiedDrug ?? pill.chosenDrug) case final drug?)
          drug.name,
    }.toList(),
    unknownCount: pills.where((p) => p.status == PillStatus.unknown).length,
    unchosenCount: pills
        .where((p) => p.status == PillStatus.candidates && p.chosenDrug == null)
        .length,
  );

  final DateTime takenAt;

  /// 저장한 약 이름, 결과 화면 순서.
  final List<String> savedNames;

  /// 저장하지 않은 모르는 약 수.
  final int unknownCount;

  /// 후보를 고르지 않아 저장하지 않은 알약 수.
  final int unchosenCount;
}

/// 1-1-4 저장 완료 시트. 「홈으로」로만 닫힌다(밀어 닫기, 바깥 누르기, 뒤로 가기도 홈으로).
/// 시트를 닫고 결과 화면으로 돌아가 한 번 더 저장하는 일을 막는다. 서버는 같은 결과가 또 오면
/// 기록을 하나 더 만든다. 그래서 저장이 끝난 결과 화면으로는 어떤 길로도 돌아가지 못하게 한다.
Future<void> showSaveDoneSheet(
  BuildContext context,
  SavedRecordSummary summary,
) => showModalBottomSheet<void>(
  context: context,
  isDismissible: false,
  enableDrag: false,
  isScrollControlled: true,
  backgroundColor: AppColors.bgSurface,
  barrierColor: AppColors.scrim,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
  ),
  builder: (context) => SaveDoneSheet(summary: summary),
);

/// 「잘못 저장했어요, 기록에서 빼기」는 12/5 지호 문구 수정으로 뺌. 지우기는 촬영 기록(2-2-d)에서만.
/// 저장 흐름에 있을 필요가 없고, 지우기는 기록 탭에서 편집하는 쪽이 사용자에게 낫다.
/// 12/12 삭제 API(#105)가 생겼지만 이 판단은 그대로라 다시 넣지 않았다.
/// 1-1-4. 화면 절반 높이, 「홈으로」는 맨 아래(12/5 지호). 체크 표시는 열릴 때 한 번 커지며 나타난다.
class SaveDoneSheet extends StatelessWidget {
  const SaveDoneSheet({super.key, required this.summary});

  final SavedRecordSummary summary;

  /// 시트 높이: 화면의 절반에서 시작해 약이 많으면 이만큼까지 커지고, 그 뒤에 스크롤한다.
  static const minHeightFactor = 0.5;
  static const maxHeightFactor = 0.9;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final notSaved = [
      if (summary.unknownCount > 0) '모르는 약 ${summary.unknownCount}개는 저장하지 않았어요',
      if (summary.unchosenCount > 0)
        '후보를 고르지 않은 약 ${summary.unchosenCount}개는 저장하지 않았어요',
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.sizeOf(context).height * minHeightFactor,
          maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s12,
              AppSpacing.s20,
              AppSpacing.s16,
            ),
            // 내용이 짧으면 「홈으로」가 맨 아래로 가고, 길면 시트가 커진다.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.lineDefault,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(top: AppSpacing.s24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Center(child: _SavedCheck()),
                              const SizedBox(height: AppSpacing.s12),
                              Semantics(
                                header: true,
                                child: Text(
                                  '저장 완료',
                                  textAlign: TextAlign.center,
                                  style: textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                formatTakenAt(summary.takenAt),
                                textAlign: TextAlign.center,
                                style: muted,
                              ),
                              const SizedBox(height: AppSpacing.s20),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.s16),
                                decoration: BoxDecoration(
                                  color: AppColors.brandSurface,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: AppSpacing.s8,
                                  children: [
                                    Text(
                                      summary.savedNames.join(', '),
                                      style: textTheme.labelMedium,
                                    ),
                                    for (final line in notSaved)
                                      Text('• $line', style: muted),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s16),
                  child: AppButton(label: '홈으로', onPressed: close),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 인디고 원 안 체크. 0.6배에서 살짝 넘쳤다가 제자리로(350ms). 움직임 줄이기 설정이면 바로 보인다.
class _SavedCheck extends StatelessWidget {
  const _SavedCheck();

  static const _size = 56.0;

  @override
  Widget build(BuildContext context) {
    const check = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: _size,
        child: Icon(Icons.check, color: AppColors.onBrand, size: 32),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return check;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Opacity(
        opacity: ((scale - 0.6) / 0.4).clamp(0.0, 1.0),
        child: Transform.scale(scale: scale, child: child),
      ),
      child: check,
    );
  }
}
