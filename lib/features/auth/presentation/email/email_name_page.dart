// 화면 04-b 프로필 설정, 이메일 가입
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/storage/app_prefs.dart';
import '../../../../core/widgets/app_toast.dart';
import '../auth_flow_draft.dart';
import '../profile_setup_view.dart';
import '../session_controller.dart';

class EmailNamePage extends ConsumerWidget {
  const EmailNamePage({super.key});

  Future<void> _submit(BuildContext context, WidgetRef ref, String name) async {
    final draft = ref.read(emailSignupDraftProvider);
    try {
      final tokens = await ref
          .read(authRepositoryProvider)
          .signupWithEmail(
            email: draft.email,
            password: draft.password,
            name: name,
            emailVerificationToken: draft.verificationToken,
          );
      await ref
          .read(sessionProvider.notifier)
          .establish(tokens, LoginMethod.email, signedUp: true);
    } on ApiException catch (exception) {
      if (!context.mounted) return;
      showAppToast(context, exception.message);
      // 인증 토큰은 30분이라 지나면 이메일 입력부터 다시 해야 한다.
      if (exception.code == ApiErrorCode.emailVerificationInvalid ||
          exception.code == ApiErrorCode.authEmailAlreadyExists) {
        context.goNamed(Routes.start);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProfileSetupView(
      description: '이름만 입력하면 가입이 끝나요.\n언제든 마이페이지에서 바꿀 수 있어요.',
      helper: '알약렌즈에서 표시할 이름이에요',
      onSubmit: (name) => _submit(context, ref, name),
    );
  }
}
