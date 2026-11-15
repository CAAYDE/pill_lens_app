import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Figma Toast. 4초 뒤 사라진다. 경고, DUR, 입력 오류는 토스트로 쓰지 않는다.
void showAppToast(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) => showAppToastOn(
  ScaffoldMessenger.of(context),
  message,
  actionLabel: actionLabel,
  onAction: onAction,
);

/// 화면이 바뀐 뒤에 띄울 때 쓴다. 이동 전에 ScaffoldMessenger.of(context)를 받아 둔다.
void showAppToastOn(
  ScaffoldMessengerState messenger,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        persist: false,
        margin: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          0,
          AppSpacing.s20,
          AppSpacing.s16,
        ),
        action: actionLabel == null
            ? null
            : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
      ),
    );
}
