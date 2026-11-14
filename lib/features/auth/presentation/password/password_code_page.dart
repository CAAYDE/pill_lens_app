// 화면 02-F-1 비밀번호 찾기, 인증번호 입력
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../auth_flow_draft.dart';
import '../widgets/code_verify_view.dart';

class PasswordCodePage extends ConsumerWidget {
  const PasswordCodePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.read(passwordResetDraftProvider);
    final repository = ref.read(authRepositoryProvider);
    return CodeVerifyView(
      headerTitle: '비밀번호 찾기',
      badge: '이메일 로그인',
      email: draft.email,
      submitLabel: '확인하고 새 비밀번호 정하기',
      note: '메일이 보이지 않으면 스팸함도 확인해 주세요.\n확인하면 새 비밀번호를 정해요.',
      initialCode: draft.codeSent,
      onResend: () => repository.sendPasswordResetCode(draft.email),
      onVerify: (code) async {
        final verified = await repository.verifyPasswordResetCode(
          email: draft.email,
          code: code,
        );
        ref.read(passwordResetDraftProvider.notifier).verified(verified.token);
        if (context.mounted) await context.pushNamed(Routes.passwordNew);
      },
    );
  }
}
