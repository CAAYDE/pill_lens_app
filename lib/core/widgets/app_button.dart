import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

enum AppButtonKind { primary, secondary, text }

/// Figma Button 컴포넌트. Primary는 화면당 하나. [loading] 중에는 눌리지 않는다.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final action = loading ? null : onPressed;
    final child = loading
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.textSecondary,
            ),
          )
        : Text(label);
    return switch (kind) {
      AppButtonKind.primary => FilledButton(
        clipBehavior: Clip.none,
        onPressed: action,
        child: child,
      ),
      AppButtonKind.secondary => OutlinedButton(
        clipBehavior: Clip.none,
        onPressed: action,
        child: child,
      ),
      AppButtonKind.text => TextButton(onPressed: action, child: child),
    };
  }
}
