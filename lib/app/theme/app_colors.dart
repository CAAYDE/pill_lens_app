import 'package:flutter/material.dart';

/// Figma 변수 컬렉션 「알약렌즈 토큰」과 같은 값.
abstract final class AppColors {
  static const primary = Color(0xFF3E3E93);
  static const primaryPressed = Color(0xFF323276);
  static const primaryTint = Color(0xFFDCDCEC);
  static const brandSurface = Color(0xFFF4F4F9);
  static const brandBlue = Color(0xFF2E75B6);
  static const brandAccent = Color(0xFF09B7A9);

  static const caution = Color(0xFFC2410C);
  static const cautionBg = Color(0xFFFFF1E6);
  static const unknown = Color(0xFF7A8491);
  static const error = Color(0xFFB42318);

  static const textPrimary = Color(0xFF1B1F24);
  static const textSecondary = Color(0xFF5B6470);
  static const textPlaceholder = Color(0xFF6B7380);
  static const onBrand = Color(0xFFFFFFFF);

  static const iconMuted = Color(0xFF8A939E);
  static const lineDefault = Color(0xFFE2E5E9);
  static const lineInteractive = Color(0xFF7A8491);

  static const bgPage = Color(0xFFF5F6F8);
  static const bgSurface = Color(0xFFFFFFFF);
  static const scrim = Color(0x801B1F24);
}

abstract final class AppSpacing {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s40 = 40.0;
}

abstract final class AppRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const segmentItem = 22.0;
  static const segmentTrack = 26.0;
  static const full = 999.0;
}

abstract final class AppGradients {
  static const capture = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.brandBlue, Color(0xFF36569F), AppColors.primary],
  );
}

abstract final class AppShadows {
  static const button = BoxShadow(
    color: Color(0x1F262B38),
    offset: Offset(0, 4),
    blurRadius: 12,
  );
  static const segment = BoxShadow(
    color: Color(0x1F262B38),
    offset: Offset(0, 2),
    blurRadius: 6,
  );
}
