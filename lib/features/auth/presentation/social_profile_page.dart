// 화면 04 프로필 설정, 소셜 가입
// 이름을 확인하면 약관 동의(04-T)로 넘어가고, 가입 API는 거기서 부른다(로그인 후보 2, 11/24).
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import 'profile_setup_view.dart';
import 'signup_terms_page.dart';
import 'social_sign_in_service.dart';

class SocialProfilePage extends StatelessWidget {
  const SocialProfilePage({super.key, required this.args});

  final SocialSignupArgs args;

  @override
  Widget build(BuildContext context) {
    final hasName = args.suggestedName?.trim().isNotEmpty ?? false;
    return ProfileSetupView(
      description: '이름만 정하면 돼요.\n언제든 마이페이지에서 바꿀 수 있어요.',
      helper: hasName
          ? '${args.provider.label}에서 가져왔어요. 수정할 수 있어요.'
          : '알약렌즈에서 표시할 이름이에요',
      initialName: args.suggestedName,
      profileImageUrl: args.profileImageUrl,
      onSubmit: (name) => context.pushNamed(
        Routes.socialTerms,
        extra: SocialSignupTermsArgs(signup: args, name: name),
      ),
    );
  }
}
