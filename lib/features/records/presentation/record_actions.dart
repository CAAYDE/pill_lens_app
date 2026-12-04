// 2-2-a 기록 제목 편집, 2-2-d 기록 지우기 팝업. 촬영 기록 목록(2)과 기록 상세(2-2-c)가 같이 쓴다.
// 제목 수정, 삭제 API가 아직 없어(백엔드 #103 「나중에 할 것」) 지금은 「준비 중」으로 안내하고 바꾸지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../domain/medication_record.dart';
import '../domain/medication_record_repository.dart';
import 'record_providers.dart';

/// 기록 제목 최대 글자 수(앱이 정함, 서버 계약이 생기면 맞춘다).
const recordTitleMaxLength = 30;

/// 제목을 바꾼다. 바꿨으면 true.
Future<bool> renameRecord(
  BuildContext context,
  WidgetRef ref,
  MedicationRecord record,
  String title,
) async {
  final trimmed = title.trim();
  if (trimmed.isEmpty || trimmed == recordTitle(record)) return true;
  try {
    await ref
        .read(medicationRecordRepositoryProvider)
        .renameRecord(record.id, trimmed);
  } on RecordEditUnavailable {
    if (context.mounted) showAppToast(context, '제목 바꾸기는 아직 준비 중이에요');
    return false;
  } on ApiException catch (error) {
    if (context.mounted) showAppToast(context, error.message);
    return false;
  }
  ref.invalidate(medicationRecordsProvider);
  return true;
}

/// 2-2-d 확인 뒤 기록을 지운다. 지웠으면 true.
///
/// 못 지운 이유는 [onFailed]로 알린다. 없으면 토스트. 시트 위처럼 토스트가 가려지는 곳에서 넘긴다.
Future<bool> confirmDeleteRecord(
  BuildContext context,
  WidgetRef ref,
  String recordId, {
  void Function(String message)? onFailed,
}) async {
  void fail(String message) {
    if (!context.mounted) return;
    onFailed != null ? onFailed(message) : showAppToast(context, message);
  }

  final confirmed = await showAppConfirmDialog(
    context,
    title: '이 기록을 지울까요?',
    // 모르는 약 사진은 저장하지 않으므로(#102) Figma의 「모르는 약 사진」 말은 뺐다.
    message: '확인한 약 기록이 지워지고 되돌릴 수 없어요.',
    confirmLabel: '지우기',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return false;
  try {
    await ref.read(medicationRecordRepositoryProvider).deleteRecord(recordId);
  } on RecordEditUnavailable {
    fail('기록 지우기는 아직 준비 중이에요');
    return false;
  } on ApiException catch (error) {
    fail(error.message);
    return false;
  }
  ref.invalidate(medicationRecordsProvider);
  if (context.mounted) showAppToast(context, '기록을 지웠어요');
  return true;
}

/// 2-2-a 제목 입력칸, 「저장」, 휴지통. 저장하거나 지우면 [onDone]으로 편집을 끝낸다.
class RecordTitleEditor extends ConsumerStatefulWidget {
  const RecordTitleEditor({
    super.key,
    required this.record,
    required this.onDone,
    this.onDeleted,
  });

  final MedicationRecord record;
  final VoidCallback onDone;

  /// 지운 뒤 할 일(상세 화면이면 닫기). 없으면 [onDone].
  final VoidCallback? onDeleted;

  @override
  ConsumerState<RecordTitleEditor> createState() => _RecordTitleEditorState();
}

class _RecordTitleEditorState extends ConsumerState<RecordTitleEditor> {
  late final _controller = TextEditingController(
    text: recordTitle(widget.record),
  );
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    await renameRecord(context, ref, widget.record, _controller.text);
    if (!mounted) return;
    setState(() => _busy = false);
    // 준비 중이어도 편집은 끝낸다(제목은 그대로).
    widget.onDone();
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() => _busy = true);
    final deleted = await confirmDeleteRecord(context, ref, widget.record.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (deleted) (widget.onDeleted ?? widget.onDone)();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.s8,
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_busy,
            maxLines: 1,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              LengthLimitingTextInputFormatter(recordTitleMaxLength),
            ],
            onSubmitted: (_) => _save(),
            style: textTheme.labelMedium,
            decoration: InputDecoration(
              isDense: true,
              labelText: '기록 이름',
              floatingLabelBehavior: FloatingLabelBehavior.never,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s12,
                vertical: AppSpacing.s12,
              ),
              filled: true,
              fillColor: AppColors.bgSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 2,
                ),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: _busy ? null : _save,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            backgroundColor: AppColors.primaryTint,
            foregroundColor: AppColors.primary,
            textStyle: textTheme.labelMedium,
          ),
          child: const Text('저장'),
        ),
        IconButton(
          onPressed: _busy ? null : _delete,
          tooltip: '기록 지우기',
          icon: const Icon(Icons.delete_outline, color: AppColors.iconMuted),
        ),
      ],
    );
  }
}
