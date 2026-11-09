// 화면 01 시작, 01-a 지난번 로그인 표시
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/widgets/step_bar.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/social_sign_in_actions.dart';
import 'terms_page.dart';

const _kakaoYellow = Color(0xFFFEE500);
const _kakaoSymbol = Color(0xFF191919);
const _naverGreen = Color(0xFF03C75A);
const _naverBorder = Color(0xFFC9CED5);

class StartPage extends ConsumerWidget {
  const StartPage({super.key});

  Future<void> _browse(BuildContext context, WidgetRef ref) async {
    await ref.read(appPrefsProvider).markStartSeen();
    if (context.mounted) context.goNamed(Routes.home);
  }

  void _openTerms(BuildContext context, TermsTab tab) =>
      context.pushNamed(Routes.terms, extra: tab);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final lastMethod = ref.read(appPrefsProvider).lastLoginMethod;

    return SocialLoginRetryHost(
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s20,
              AppSpacing.s16,
              AppSpacing.s20,
              AppSpacing.s16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const StepBar(filled: 1, total: 3),
                const SizedBox(height: AppSpacing.s24),
                Row(
                  spacing: AppSpacing.s8,
                  children: [
                    Image.asset('assets/images/app_logo.png', width: 36),
                    Text(
                      '알약렌즈',
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s24),
                Text(
                  '약통 한 칸을 찍으면\n무슨 약인지 알려드려요',
                  style: textTheme.displaySmall,
                ),
                const SizedBox(height: AppSpacing.s12),
                Text(
                  '확인한 약은 기록으로 차곡차곡\n확실하지 않은 약은 짐작하지 않고\n모른다고 말씀드려요.',
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.s40),
                _LastLoginBadge(
                  show: lastMethod == LoginMethod.kakao,
                  child: _SocialButton(
                    label: '카카오로 시작하기',
                    color: _kakaoYellow,
                    borderColor: _kakaoYellow,
                    highlighted: lastMethod == LoginMethod.kakao,
                    leading: const CustomPaint(
                      size: Size.square(26),
                      painter: _KakaoSymbolPainter(),
                    ),
                    onPressed: () =>
                        startSocialSignIn(context, ref, SocialProvider.kakao),
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                _LastLoginBadge(
                  show: lastMethod == LoginMethod.naver,
                  child: _SocialButton(
                    label: '네이버로 시작하기',
                    color: AppColors.bgSurface,
                    borderColor: _naverBorder,
                    highlighted: lastMethod == LoginMethod.naver,
                    leading: Text(
                      'N',
                      style: textTheme.headlineSmall?.copyWith(
                        color: _naverGreen,
                      ),
                    ),
                    onPressed: () =>
                        startSocialSignIn(context, ref, SocialProvider.naver),
                  ),
                ),
                const SizedBox(height: AppSpacing.s8),
                _LastLoginBadge(
                  show: lastMethod == LoginMethod.email,
                  child: TextButton.icon(
                    onPressed: () => context.pushNamed(Routes.emailSignup),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    icon: const Icon(Icons.mail_outline, size: 22),
                    label: const Text('이메일로 시작하기'),
                  ),
                ),
                Text(
                  '처음이면 가입되고, 계정이 있으면 로그인돼요.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.s8),
                TextButton(
                  onPressed: () => _browse(context, ref),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    textStyle: textTheme.labelMedium?.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  child: const Text('가입 없이 둘러보기'),
                ),
                Text(
                  '알약 촬영, 식별, 약 정보 확인은 가입 없이 돼요. 기록은 남지 않아요.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.s8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: AppSpacing.s24,
                  children: [
                    for (final tab in TermsTab.values)
                      TextButton(
                        onPressed: () => _openTerms(context, tab),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          textStyle: textTheme.bodySmall,
                        ),
                        child: Text(tab.label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.color,
    required this.borderColor,
    required this.highlighted,
    required this.leading,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final Color borderColor;
  final bool highlighted;
  final Widget leading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: AppColors.textPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: Theme.of(context).textTheme.labelMedium,
        side: highlighted
            ? const BorderSide(color: AppColors.primary, width: 2.5)
            : BorderSide(color: borderColor),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(alignment: Alignment.centerLeft, child: leading),
          Text(label),
        ],
      ),
    );
  }
}

/// 01-a. 지난번에 로그인한 방법 위에 말풍선을 띄운다.
class _LastLoginBadge extends StatelessWidget {
  const _LastLoginBadge({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -22,
          right: AppSpacing.s12,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s8,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              '지난번에 이걸로 로그인했어요',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.onBrand),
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
