// 화면 04-b 프로필 설정, 이메일 가입
// 이름을 정하면 약관 동의(04-b-T)로 넘어가고, 가입 API는 거기서 부른다(로그인 후보 2, 11/24).
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router.dart';
import '../profile_setup_view.dart';

class EmailNamePage extends StatelessWidget {
  const EmailNamePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProfileSetupView(
      description: '이름만 입력하면 가입이 끝나요.\n언제든 마이페이지에서 바꿀 수 있어요.',
      helper: '알약렌즈에서 표시할 이름이에요',
      onSubmit: (name) => context.pushNamed(Routes.emailTerms, extra: name),
    );
  }
}
