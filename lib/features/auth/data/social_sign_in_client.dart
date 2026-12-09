import 'package:flutter/services.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import '../domain/auth_models.dart';

class SocialSignInCancelled implements Exception {
  const SocialSignInCancelled();
}

class SocialSignInFailed implements Exception {
  const SocialSignInFailed();
}

/// 카카오, 네이버 SDK로 로그인해서 access token을 받아 온다.
abstract interface class SocialSignInClient {
  /// 사용자가 취소하면 [SocialSignInCancelled], 그 밖의 실패는 [SocialSignInFailed].
  Future<String> signIn(SocialProvider provider);
  Future<void> signOut(SocialProvider provider);

  /// 회원 탈퇴 뒤 연동을 끊는다. 실패해도 탈퇴는 끝난 것으로 본다.
  Future<void> unlink(SocialProvider provider);
}

class SdkSocialSignInClient implements SocialSignInClient {
  static const _kakaoCanceled = 'CANCELED';

  @override
  Future<String> signIn(SocialProvider provider) => switch (provider) {
    SocialProvider.kakao => _signInKakao(),
    SocialProvider.naver => _signInNaver(),
  };

  Future<String> _signInKakao() async {
    try {
      final token = await isKakaoTalkInstalled()
          ? await _loginWithKakaoTalk()
          : await UserApi.instance.loginWithKakaoAccount();
      return token.accessToken;
    } on PlatformException catch (exception) {
      if (exception.code == _kakaoCanceled) {
        throw const SocialSignInCancelled();
      }
      throw const SocialSignInFailed();
    } on KakaoAuthException catch (exception) {
      if (exception.error == AuthErrorCause.accessDenied) {
        throw const SocialSignInCancelled();
      }
      throw const SocialSignInFailed();
    } on KakaoException {
      throw const SocialSignInFailed();
    }
  }

  Future<OAuthToken> _loginWithKakaoTalk() async {
    try {
      return await UserApi.instance.loginWithKakaoTalk();
    } on PlatformException catch (exception) {
      if (exception.code == _kakaoCanceled) rethrow;
      // 카카오톡에 연결된 계정이 없으면 카카오계정 로그인으로 넘어간다.
      return UserApi.instance.loginWithKakaoAccount();
    }
  }

  Future<String> _signInNaver() async {
    final result = await FlutterNaverLogin.logIn();
    if (result.status != NaverLoginStatus.loggedIn) {
      // 네이버 SDK는 사용자가 취소하면(뒤로 가기 포함) 문구 없이 loggedOut을 돌려준다.
      // 카카오 취소와 같은 「로그인을 취소했어요」가 나오게 취소로 본다.
      if (result.status == NaverLoginStatus.loggedOut ||
          (result.errorMessage?.contains('cancel') ?? false)) {
        throw const SocialSignInCancelled();
      }
      throw const SocialSignInFailed();
    }
    final token = await FlutterNaverLogin.getCurrentAccessToken();
    return token.accessToken;
  }

  @override
  Future<void> signOut(SocialProvider provider) async {
    try {
      switch (provider) {
        case SocialProvider.kakao:
          await UserApi.instance.logout();
        case SocialProvider.naver:
          await FlutterNaverLogin.logOut();
      }
    } on Exception {
      // SDK 세션을 못 지워도 앱 로그아웃은 끝난 것으로 본다.
    }
  }

  @override
  Future<void> unlink(SocialProvider provider) async {
    try {
      switch (provider) {
        case SocialProvider.kakao:
          await UserApi.instance.unlink();
        case SocialProvider.naver:
          await FlutterNaverLogin.logOutAndDeleteToken();
      }
    } on Exception {
      // 서버 탈퇴는 이미 끝났다. 연동 해제 실패는 무시한다.
    }
  }
}
