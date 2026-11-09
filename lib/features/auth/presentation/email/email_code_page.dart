// 화면 03-D 이메일 인증, 03-D-1 틀림, 03-D-2 만료, 03-D-3 발송 한도
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/router.dart';
import '../auth_flow_draft.dart';
import '../widgets/code_verify_view.dart';

class EmailCodePage extends ConsumerWidget {
  const EmailCodePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.read(emailSignupDraftProvider);
    final repository = ref.read(authRepositoryProvider);
    return CodeVerifyView(
      headerTitle: '이메일 인증',
      badge: '이메일 확인',
      email: draft.email,
      submitLabel: '인증하고 다음으로',
      note: '메일이 보이지 않으면 스팸함도 확인해 주세요.\n인증하면 이름을 입력해요.',
      initialCode: draft.codeSent,
      onResend: () => repository.sendSignupCode(draft.email),
      onVerify: (code) async {
        final verified = await repository.verifySignupCode(
          email: draft.email,
          code: code,
        );
        ref.read(emailSignupDraftProvider.notifier).verified(verified.token);
        if (context.mounted) await context.pushNamed(Routes.emailName);
      },
    );
  }
}
