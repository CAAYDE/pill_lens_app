import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Figma 확인 팝업(3-2 로그아웃, 3-3 회원 탈퇴 모양). 확인을 누르면 true, 취소나 바깥을 누르면 false.
///
/// [destructive]는 되돌릴 수 없는 행동일 때 켠다. 확인 버튼이 회색으로 바뀐다.
/// [message]가 없으면 제목만 보인다.
/// [content]는 설명 아래, 버튼 위에 넣는다. 무엇을 지우는지 보여 줄 때 쓴다(1-2-g 처방 요약, 12/11).
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  Widget? content,
  required String confirmLabel,
  String cancelLabel = '취소',
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.scrim,
    builder: (context) => _AppConfirmDialog(
      title: title,
      message: message,
      content: content,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
    ),
  );
  return confirmed ?? false;
}

class _AppConfirmDialog extends StatelessWidget {
  const _AppConfirmDialog({
    required this.title,
    required this.message,
    required this.content,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
  });

  static const _buttonHeight = 48.0;
  static const _cancelBorder = Color(0xFFC9CED5);

  final String title;
  final String? message;
  final Widget? content;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;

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
              Text(title, style: textTheme.titleLarge),
              if (message case final message?) ...[
                const SizedBox(height: AppSpacing.s12),
                Text(
                  message,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (content case final content?) ...[
                const SizedBox(height: AppSpacing.s16),
                content,
              ],
              const SizedBox(height: AppSpacing.s24),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      clipBehavior: Clip.none,
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size.fromHeight(_buttonHeight),
                        side: const BorderSide(color: _cancelBorder),
                        textStyle: textTheme.labelMedium,
                      ),
                      child: Text(cancelLabel),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      clipBehavior: Clip.none,
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: destructive
                            ? AppColors.textSecondary
                            : AppColors.primary,
                        minimumSize: const Size.fromHeight(_buttonHeight),
                        textStyle: textTheme.labelMedium,
                      ),
                      child: Text(confirmLabel),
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
