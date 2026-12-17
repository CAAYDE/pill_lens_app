import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

const _kakaoYellow = Color(0xFFFEE500);
const _kakaoSymbol = Color(0xFF191919);
const _naverGreen = Color(0xFF03C75A);
const _buttonHeight = 56.0;

/// 카카오 로그인 버튼. 노란 바탕에 말풍선 심볼과 문구를 가운데 둔다.
class KakaoLoginButton extends StatelessWidget {
  const KakaoLoginButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _BrandButton(
      background: _kakaoYellow,
      foreground: AppColors.textPrimary,
      onPressed: onPressed,
      leading: const CustomPaint(
        size: Size.square(26),
        painter: _KakaoSymbolPainter(),
      ),
      label: '카카오 로그인',
    );
  }
}

/// 네이버 로그인 버튼. 초록 바탕에 흰 N과 문구.
class NaverLoginButton extends StatelessWidget {
  const NaverLoginButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _BrandButton(
      background: _naverGreen,
      foreground: AppColors.onBrand,
      onPressed: onPressed,
      leading: const Text(
        'N',
        style: TextStyle(
          fontSize: 24,
          height: 1,
          fontWeight: FontWeight.w900,
          color: AppColors.onBrand,
        ),
      ),
      label: '네이버 로그인',
    );
  }
}

class _BrandButton extends StatelessWidget {
  const _BrandButton({
    required this.background,
    required this.foreground,
    required this.onPressed,
    required this.leading,
    required this.label,
  });

  final Color background;
  final Color foreground;
  final VoidCallback onPressed;
  final Widget leading;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      clipBehavior: Clip.none,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        minimumSize: const Size.fromHeight(_buttonHeight),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: Theme.of(context).textTheme.labelMedium,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.s8,
        children: [leading, Text(label)],
      ),
    );
  }
}

/// 마지막에 로그인한 방법의 버튼 오른쪽 위에 「최근 로그인」 배지를 띄운다(01-a).
class LastLoginBadge extends StatelessWidget {
  const LastLoginBadge({super.key, required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          left: -4,
          top: -4,
          right: -4,
          bottom: -4,
          child: IgnorePointer(
            child: DecoratedBox(
              key: const ValueKey('recent-login-outline'),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary, width: 2),
                borderRadius: BorderRadius.circular(AppRadius.xl + 4),
              ),
            ),
          ),
        ),
        Positioned(
          top: -14,
          right: AppSpacing.s12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              '최근 로그인',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 14,
                height: 1.5,
                color: AppColors.onBrand,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Figma 「카카오 심볼」과 같은 모양.
class _KakaoSymbolPainter extends CustomPainter {
  const _KakaoSymbolPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 26;
    final path = Path()
      ..moveTo(13, 0)
      ..cubicTo(5.41667, 0, 0, 4.72727, 0, 10.6364)
      ..cubicTo(0, 15.3636, 3.25, 18.9091, 7.58333, 20.0909)
      ..lineTo(5.41667, 26)
      ..lineTo(13, 21.2727)
      ..cubicTo(20.5833, 21.2727, 26, 16.5455, 26, 10.6364)
      ..cubicTo(26, 4.72727, 20.5833, 0, 13, 0)
      ..close();
    canvas
      ..scale(scale)
      ..drawPath(path, Paint()..color = _kakaoSymbol);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
