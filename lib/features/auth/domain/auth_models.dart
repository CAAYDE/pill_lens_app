import '../../../core/storage/app_prefs.dart';
import '../../../core/storage/token_storage.dart';

enum SocialProvider {
  kakao('kakao', '카카오', LoginMethod.kakao),
  naver('naver', '네이버', LoginMethod.naver);

  const SocialProvider(this.path, this.label, this.loginMethod);

  final String path;
  final String label;
  final LoginMethod loginMethod;

  static SocialProvider? fromLoginMethod(LoginMethod? method) {
    for (final provider in values) {
      if (provider.loginMethod == method) return provider;
    }
    return null;
  }
}

/// 인증번호 메일 발송 결과. [debugCode]는 메일 키가 없는 개발 서버에서만 온다.
class CodeSent {
  const CodeSent({required this.expiresInSeconds, this.debugCode});

  factory CodeSent.fromJson(Map<String, dynamic> json) => CodeSent(
    expiresInSeconds: json['expiresInSeconds'] as int,
    debugCode: json['debugCode'] as String?,
  );

  final int expiresInSeconds;
  final String? debugCode;
}

/// 인증번호 확인 결과. [token]은 30분 동안 한 번만 쓸 수 있다.
class VerifiedCode {
  const VerifiedCode({required this.token, required this.expiresInSeconds});

  factory VerifiedCode.fromJson(Map<String, dynamic> json) => VerifiedCode(
    token: json['verificationToken'] as String,
    expiresInSeconds: json['expiresInSeconds'] as int,
  );

  final String token;
  final int expiresInSeconds;
}

sealed class SocialLoginResult {
  const SocialLoginResult();
}

class SocialLoggedIn extends SocialLoginResult {
  const SocialLoggedIn(this.tokens);

  final TokenPair tokens;
}

class SocialSignupRequired extends SocialLoginResult {
  const SocialSignupRequired({required this.signupToken, this.suggestedName});

  /// 10분 동안 유효하다.
  final String signupToken;
  final String? suggestedName;
}

class Me {
  const Me({required this.id, required this.name});

  factory Me.fromJson(Map<String, dynamic> json) =>
      Me(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}
