// 화면 01 시작(Figma 2 시안 「B-1 시작 화면(시작하기만)」, 11/24)
// 로고와 한 줄 소개, 「시작하기」만 둔다. 로그인 방법은 다음 화면(02-E 로그인)에서 고른다.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../auth/presentation/social_sign_in_actions.dart';

class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 01-b. 간편 로그인하러 나간 사이 앱이 정리됐으면 다시 켤 때 이 화면으로 오므로 여기서 안내한다.
    return SocialLoginRetryHost(
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s24,
              AppSpacing.s16,
              AppSpacing.s24,
              AppSpacing.s24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: AppSpacing.s20,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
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
                      Text(
                        '촬영 한번으로 알약 검색',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontSize: 22,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                AppButton(
                  label: '시작하기',
                  onPressed: () => context.pushNamed(Routes.login),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
