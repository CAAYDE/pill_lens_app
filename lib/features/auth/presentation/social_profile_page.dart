// 화면 04 프로필 설정, 소셜 가입
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_toast.dart';
import 'profile_setup_view.dart';
import 'session_controller.dart';
import 'social_sign_in_service.dart';

class SocialProfilePage extends ConsumerWidget {
  const SocialProfilePage({super.key, required this.args});

  final SocialSignupArgs args;

  Future<void> _submit(BuildContext context, WidgetRef ref, String name) async {
    try {
      final tokens = await ref
          .read(authRepositoryProvider)
          .completeSocialSignup(signupToken: args.signupToken, name: name);
      await ref
          .read(sessionProvider.notifier)
          .establish(tokens, args.provider.loginMethod, signedUp: true);
    } on ApiException catch (exception) {
      if (!context.mounted) return;
      showAppToast(context, exception.message);
      // 가입 토큰은 10분이라 지나면 로그인부터 다시 해야 한다.
      if (exception.code == ApiErrorCode.authInvalidSignupToken) {
        context.goNamed(Routes.start);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasName = args.suggestedName?.trim().isNotEmpty ?? false;
    return ProfileSetupView(
      description: '이름만 정하면 돼요.\n언제든 마이페이지에서 바꿀 수 있어요.',
      helper: hasName
          ? '${args.provider.label}에서 가져왔어요. 수정할 수 있어요.'
          : '알약렌즈에서 표시할 이름이에요',
      initialName: args.suggestedName,
      onSubmit: (name) => _submit(context, ref, name),
    );
  }
}
