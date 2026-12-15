import 'dart:typed_data';

import '../../../core/storage/token_storage.dart';
import 'auth_models.dart';

/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
abstract interface class AuthRepository {
  // 이메일 가입 (02-D → 03-D → 04-b)
  Future<CodeSent> sendSignupCode(String email);
  Future<VerifiedCode> verifySignupCode({
    required String email,
    required String code,
  });
  Future<TokenPair> signupWithEmail({
    required String email,
    required String password,
    required String name,
    required String emailVerificationToken,
  });

  // 이메일 로그인 (02-E)
  Future<TokenPair> loginWithEmail({
    required String email,
    required String password,
  });

  // 비밀번호 재설정 (02-F → 02-F-1 → 02-F-2)
  Future<CodeSent> sendPasswordResetCode(String email);
  Future<VerifiedCode> verifyPasswordResetCode({
    required String email,
    required String code,
  });
  Future<TokenPair> resetPassword({
    required String email,
    required String newPassword,
    required String resetToken,
  });

  // 간편로그인 (01 → 04)
  Future<SocialLoginResult> loginWithSocial(
    SocialProvider provider,
    String sdkAccessToken,
  );
  Future<TokenPair> completeSocialSignup({
    required String signupToken,
    String? name,
  });

  Future<void> logout(String refreshToken);
  Future<Me> fetchMe();

  // 마이페이지 (3-1 이름 수정, 3-1-1 비밀번호 수정, 3-3 회원 탈퇴)
  Future<void> uploadProfileImage(Uint8List jpeg);
  Future<void> deleteProfileImage();

  Future<void> updateName(String name);

  /// 성공하면 서버가 이 기기를 포함한 모든 기기를 로그아웃시킨다.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// 계정과 기록을 서버에서 바로 지운다. 소셜 연동 해제는 앱이 SDK로 한다.
  Future<void> withdraw();
}
