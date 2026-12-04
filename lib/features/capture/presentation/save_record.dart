// 1-1-2 「기록에 저장」과 1-1-4 저장 완료 시트(복용 기록 저장 API, 백엔드 #102).
// 확인한 약(찾았어요, 후보 중 고른 약)의 코드만 저장한다. 모르는 약, 고르지 않은 후보, 사진은 저장하지 않는다.
// 안전 규칙 5: 저장되지 않은 알약이 있으면 시트에서 개수를 함께 알린다(12/4 지호, 문구는 임시).
// 저장할 약이 없으면 버튼을 누를 때 팝업으로 이유를 알린다(12/5 지호).
// 시트의 「기록에서 빼기」는 삭제 API가 없어 지금은 준비 중으로 안내한다(12/5 지호).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_error_text.dart';
import '../../records/presentation/record_actions.dart';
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
    final drugs = recordDrugsFrom(pills);
    if (drugs.isEmpty) return _explainNothingToSave(pills);
    final takenAt = session.takenAt ?? DateTime.now();
    setState(() {
      _saving = true;
      _error = null;
    });
    final String recordId;
    try {
      recordId = await ref
          .read(medicationRecordRepositoryProvider)
          .saveRecord(takenAt: takenAt, drugs: drugs);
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
      SavedRecordSummary.from(pills, recordId: recordId, takenAt: takenAt),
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
    required this.recordId,
    required this.takenAt,
    required this.savedNames,
    required this.unknownCount,
    required this.unchosenCount,
  });

  factory SavedRecordSummary.from(
    List<CapturedPill> pills, {
    required String recordId,
    required DateTime takenAt,
  }) => SavedRecordSummary(
    recordId: recordId,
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

  /// 서버가 준 기록 id(#102 응답). 「기록에서 빼기」에 쓴다.
  final String recordId;

  final DateTime takenAt;

  /// 저장한 약 이름, 결과 화면 순서.
  final List<String> savedNames;

  /// 저장하지 않은 모르는 약 수.
  final int unknownCount;

  /// 후보를 고르지 않아 저장하지 않은 알약 수.
  final int unchosenCount;
}

/// 1-1-4 저장 완료 시트. 「홈으로」로만 닫힌다(밀어 닫기, 바깥 누르기, 뒤로 가기도 홈으로).
/// 시트를 닫고 결과 화면으로 돌아가 한 번 더 저장하는 일을 막는다.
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

class SaveDoneSheet extends ConsumerStatefulWidget {
  const SaveDoneSheet({super.key, required this.summary});

  final SavedRecordSummary summary;

  @override
  ConsumerState<SaveDoneSheet> createState() => _SaveDoneSheetState();
}

class _SaveDoneSheetState extends ConsumerState<SaveDoneSheet> {
  bool _removing = false;

  /// 못 뺀 이유. 시트가 토스트를 가려서 시트 안에 보인다.
  String? _removeError;

  void _close() => Navigator.of(context).pop();

  Future<void> _remove() async {
    if (_removing) return;
    setState(() {
      _removing = true;
      _removeError = null;
    });
    final removed = await confirmDeleteRecord(
      context,
      ref,
      widget.summary.recordId,
      onFailed: (message) => setState(() => _removeError = message),
    );
    if (!mounted) return;
    setState(() => _removing = false);
    if (removed) _close();
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final removeError = _removeError;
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
        if (!didPop) _close();
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s20,
            AppSpacing.s12,
            AppSpacing.s20,
            AppSpacing.s16,
          ),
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
              const SizedBox(height: AppSpacing.s20),
              Row(
                spacing: AppSpacing.s12,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      color: AppColors.onBrand,
                      size: 24,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            '확인 기록에 저장했어요',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        Text(formatTakenAt(summary.takenAt), style: muted),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: AppColors.brandSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.s8,
                  children: [
                    Text(
                      summary.savedNames.join(', '),
                      style: textTheme.labelMedium,
                    ),
                    for (final line in notSaved) Text('• $line', style: muted),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text('확인한 약의 이름만 저장하고 사진은 저장하지 않아요.', style: muted),
              const SizedBox(height: AppSpacing.s20),
              AppButton(label: '홈으로', onPressed: _close),
              if (removeError != null) ...[
                const SizedBox(height: AppSpacing.s8),
                AppErrorText(removeError),
              ],
              AppButton(
                label: '잘못 저장했어요, 기록에서 빼기',
                kind: AppButtonKind.text,
                onPressed: _removing ? null : _remove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
