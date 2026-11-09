import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Figma 텍스트 스타일과 같은 값. 화면에서는 Theme.of(context).textTheme으로 쓴다.
abstract final class AppTextStyles {
  static const fontFamily = 'IBMPlexSansKR';

  static const display = TextStyle(
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w700,
  );
  static const titleLg = TextStyle(
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
  );

  /// 결과 카드와 약 상세의 제품명. 24 이상 약속.
  static const pillName = TextStyle(
    fontFamily: fontFamily,
    color: AppColors.textPrimary,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w700,
  );
  static const titleMd = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w700,
  );
  static const titleSm = TextStyle(
    fontSize: 19,
    height: 26 / 19,
    fontWeight: FontWeight.w600,
  );
  static const bodyLg = TextStyle(
    fontSize: 18,
    height: 28 / 18,
    fontWeight: FontWeight.w400,
  );
  static const bodyMd = TextStyle(
    fontSize: 17,
    height: 26 / 17,
    fontWeight: FontWeight.w400,
  );
  static const bodySm = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w400,
  );
  static const labelLg = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w600,
  );
  static const labelMd = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
  );

  static TextTheme textTheme() =>
      const TextTheme(
        displaySmall: display,
        headlineSmall: titleLg,
        titleLarge: titleMd,
        titleMedium: titleSm,
        bodyLarge: bodyLg,
        bodyMedium: bodyMd,
        bodySmall: bodySm,
        labelLarge: labelLg,
        labelMedium: labelMd,
      ).apply(
        fontFamily: fontFamily,
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      );
}
