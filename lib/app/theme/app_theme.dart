import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

abstract final class AppTheme {
  static const _buttonHeight = 56.0;
  static const _textButtonHeight = 48.0;

  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
  );

  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.xl),
  );

  static Widget _buttonBackground(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    if (states.contains(WidgetState.disabled)) return child ?? const SizedBox();
    return CustomPaint(painter: const _ButtonShadowPainter(), child: child);
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onBrand,
      secondary: AppColors.brandBlue,
      primaryContainer: AppColors.primaryTint,
      onPrimaryContainer: AppColors.primaryPressed,
      error: AppColors.error,
      surface: AppColors.bgSurface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.lineInteractive,
      outlineVariant: AppColors.lineDefault,
      scrim: AppColors.scrim,
    );
    final textTheme = AppTextStyles.textTheme();

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppTextStyles.fontFamily,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.bgPage,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onBrand,
          disabledBackgroundColor: AppColors.lineDefault,
          disabledForegroundColor: AppColors.textSecondary,
          minimumSize: const Size.fromHeight(_buttonHeight),
          shape: _buttonShape,
          textStyle: textTheme.labelLarge,
        ).copyWith(backgroundBuilder: _buttonBackground),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.lineDefault,
          disabledForegroundColor: AppColors.textSecondary,
          minimumSize: const Size.fromHeight(_buttonHeight),
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          shape: _buttonShape,
          textStyle: textTheme.labelLarge,
        ).copyWith(backgroundBuilder: _buttonBackground),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.textSecondary,
          minimumSize: const Size.fromHeight(_textButtonHeight),
          shape: _shape,
          textStyle: textTheme.labelMedium,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.onBrand,
        ),
        actionTextColor: AppColors.primaryTint,
        behavior: SnackBarBehavior.floating,
        shape: _shape,
      ),
    );
  }
}

class _ButtonShadowPainter extends CustomPainter {
  const _ButtonShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const shadow = AppShadows.button;
    final outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(AppRadius.xl),
    );
    canvas.save();
    // The button's Material already paints its surface underneath this layer.
    // Exclude it so the shadow stays outside even on transparent outlines.
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(outline.outerRect.inflate(shadow.blurRadius * 3))
        ..addRRect(outline),
    );
    canvas.drawRRect(outline.shift(shadow.offset), shadow.toPaint());
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ButtonShadowPainter oldDelegate) => false;
}
