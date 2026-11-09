// 화면 01 시작 (임시). 라우터와 소셜 로그인 확인용 버튼만 있고 실제 화면으로 교체한다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/presentation/social_sign_in_actions.dart';

class StartPage extends ConsumerWidget {
  const StartPage({super.key});

  Future<void> _browse(BuildContext context, WidgetRef ref) async {
    await ref.read(appPrefsProvider).markStartSeen();
    if (context.mounted) context.goNamed(Routes.home);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SocialLoginRetryHost(
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.s12,
              children: [
                for (final provider in SocialProvider.values)
                  AppButton(
                    label: '${provider.label}로 시작하기',
                    onPressed: () => startSocialSignIn(context, ref, provider),
                  ),
                AppButton(
                  label: '이메일로 시작하기',
                  kind: AppButtonKind.secondary,
                  onPressed: () => context.pushNamed(Routes.emailSignup),
                ),
                AppButton(
                  label: '가입 없이 둘러보기',
                  kind: AppButtonKind.text,
                  onPressed: () => _browse(context, ref),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
