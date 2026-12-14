// 09-E 이미 추가된 약 확인(12/9 회의, 12/10 지호). 09 「확인하고 다음으로」에서 이미 등록한 약이 있으면 띄운다.
// 버튼은 「취소 / 빼고 저장하기」, 「그대로 저장」 체크칸 하나를 켜면 겹친 약도 빼지 않고 저장한다.
// 모양은 공용 확인 팝업(app_confirm_dialog)과 같게 맞췄다. 체크칸과 약 목록이 있어 따로 만든다.
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';

enum DuplicateDrugsChoice {
  /// 아무것도 저장하지 않고 09에 머문다.
  cancel,

  /// 겹친 약만 빼고 저장한다.
  skip,

  /// 겹친 약도 그대로 저장한다.
  keep,
}

/// 바깥을 누르거나 뒤로 가면 [DuplicateDrugsChoice.cancel].
Future<DuplicateDrugsChoice> showDuplicateDrugsDialog(
  BuildContext context, {
  required List<String> drugNames,
}) async {
  final choice = await showDialog<DuplicateDrugsChoice>(
    context: context,
    barrierColor: AppColors.scrim,
    builder: (context) => _DuplicateDrugsDialog(drugNames: drugNames),
  );
  return choice ?? DuplicateDrugsChoice.cancel;
}

class _DuplicateDrugsDialog extends StatefulWidget {
  const _DuplicateDrugsDialog({required this.drugNames});

  final List<String> drugNames;

  @override
  State<_DuplicateDrugsDialog> createState() => _DuplicateDrugsDialogState();
}

class _DuplicateDrugsDialogState extends State<_DuplicateDrugsDialog> {
  static const _buttonHeight = 48.0;
  static const _cancelBorder = Color(0xFFC9CED5);

  bool _keep = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: AppColors.bgSurface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.s24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 342),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('이미 추가된 약이 있어요', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s12),
              Text(
                '이미 등록한 처방에 있는 약이에요. 이 약을 빼고 저장할까요?',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              // 약이 많으면 목록만 스크롤한다.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s4,
                    children: [
                      for (final name in widget.drugNames)
                        Text(name, style: textTheme.labelMedium),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => setState(() => _keep = !_keep),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Checkbox(
                        value: _keep,
                        onChanged: (value) =>
                            setState(() => _keep = value ?? false),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(
                        child: Text('그대로 저장', style: textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      clipBehavior: Clip.none,
                      onPressed: () =>
                          Navigator.pop(context, DuplicateDrugsChoice.cancel),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size.fromHeight(_buttonHeight),
                        side: const BorderSide(color: _cancelBorder),
                        textStyle: textTheme.labelMedium,
                      ),
                      child: const Text('취소'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      clipBehavior: Clip.none,
                      onPressed: () => Navigator.pop(
                        context,
                        _keep
                            ? DuplicateDrugsChoice.keep
                            : DuplicateDrugsChoice.skip,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(_buttonHeight),
                        textStyle: textTheme.labelMedium,
                      ),
                      // 체크하면 빼지 않으므로 문구도 바꾼다.
                      child: Text(_keep ? '저장하기' : '빼고 저장하기'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
