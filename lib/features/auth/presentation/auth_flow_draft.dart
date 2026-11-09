import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth_models.dart';

/// 가입, 재설정 중에 화면을 넘어가며 들고 다니는 값. 메모리에만 두고 기기에 저장하지 않는다.
class AuthFlowDraft {
  const AuthFlowDraft({
    this.email = '',
    this.password = '',
    this.verificationToken = '',
    this.codeSent,
  });

  final String email;

  /// 이메일 가입에서만 쓴다.
  final String password;
  final String verificationToken;

  /// null이면 하루 발송 한도에 걸린 상태로 인증번호 화면을 연다.
  final CodeSent? codeSent;
}

class AuthFlowDraftController extends Notifier<AuthFlowDraft> {
  @override
  AuthFlowDraft build() => const AuthFlowDraft();

  void codeRequested({
    required String email,
    String password = '',
    CodeSent? codeSent,
  }) {
    state = AuthFlowDraft(email: email, password: password, codeSent: codeSent);
  }

  void verified(String token) {
    state = AuthFlowDraft(
      email: state.email,
      password: state.password,
      verificationToken: token,
      codeSent: state.codeSent,
    );
  }
}

// autoDispose라 흐름의 첫 화면이 닫히면 비밀번호도 메모리에서 사라진다.
// 첫 화면이 build에서 watch해 흐름이 끝날 때까지 살려 둔다.
final emailSignupDraftProvider =
    NotifierProvider.autoDispose<AuthFlowDraftController, AuthFlowDraft>(
      AuthFlowDraftController.new,
    );

final passwordResetDraftProvider =
    NotifierProvider.autoDispose<AuthFlowDraftController, AuthFlowDraft>(
      AuthFlowDraftController.new,
    );
