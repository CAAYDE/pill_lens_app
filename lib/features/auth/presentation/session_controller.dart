import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/app_prefs.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/auth_models.dart';

enum SessionStatus { restoring, guest, authenticated }

final sessionProvider = NotifierProvider<SessionController, SessionStatus>(
  SessionController.new,
);

/// 로그인 상태의 단일 출처. 라우터가 이 값을 보고 화면을 정한다.
class SessionController extends Notifier<SessionStatus> {
  @override
  SessionStatus build() {
    unawaited(_restore());
    return SessionStatus.restoring;
  }

  TokenStorage get _tokens => ref.read(tokenStorageProvider);

  AppPrefs get _prefs => ref.read(appPrefsProvider);

  Future<void> _restore() async {
    try {
      final refreshToken = await _tokens.readRefreshToken();
      // 토큰이 살아 있는지는 첫 API 호출 때 인터셉터가 확인한다. 오프라인이어도 로그인을 유지한다.
      state = refreshToken == null
          ? SessionStatus.guest
          : SessionStatus.authenticated;
    } on Exception {
      // 보안 저장소를 못 읽으면(기기 복원 등) 다시 로그인하게 한다.
      await _tokens.clear().catchError((_) {});
      state = SessionStatus.guest;
    }
  }

  /// 이번에 받은 토큰이 가입으로 받은 것인지. 라우터가 05로 보낼지 정할 때 본다.
  bool get justSignedUp => _justSignedUp;
  bool _justSignedUp = false;

  /// 로그인이나 가입이 끝나 토큰을 받았을 때 부른다. 갈 곳은 라우터가 정한다.
  /// 가입을 마친 화면(04-T, 04-b-T 약관 동의)은 [signedUp]을 true로 준다.
  Future<void> establish(
    TokenPair tokens,
    LoginMethod method, {
    bool signedUp = false,
  }) async {
    _justSignedUp = signedUp;
    await _tokens.save(tokens);
    await _prefs.setLastLoginMethod(method);
    state = SessionStatus.authenticated;
  }

  Future<void> logout() async {
    final refreshToken = await _tokens.readRefreshToken();
    if (refreshToken != null) {
      try {
        await ref.read(authRepositoryProvider).logout(refreshToken);
      } on ApiException {
        // 서버 호출이 실패해도 기기에서는 로그아웃한다.
      }
    }
    final provider = SocialProvider.fromLoginMethod(_prefs.lastLoginMethod);
    if (provider != null) {
      await ref.read(socialSignInClientProvider).signOut(provider);
    }
    await _tokens.clear();
    state = SessionStatus.guest;
  }

  /// 비밀번호를 바꾸면 서버가 모든 기기를 로그아웃시킨다. 기기의 토큰을 지우고 01 시작으로 보낸다.
  Future<void> clearLocalSession() async {
    await _tokens.clear();
    state = SessionStatus.guest;
  }

  /// 3-3 회원 탈퇴. 서버 호출이 실패하면 ApiException을 그대로 던지고 로그인은 유지한다.
  Future<void> withdraw() async {
    await ref.read(authRepositoryProvider).withdraw();
    final provider = SocialProvider.fromLoginMethod(_prefs.lastLoginMethod);
    await _prefs.clearLastLoginMethod();
    if (provider != null) {
      await ref.read(socialSignInClientProvider).unlink(provider);
    }
    await _tokens.clear();
    state = SessionStatus.guest;
  }

  /// refresh까지 실패해 토큰이 지워졌을 때 인터셉터가 부른다.
  void expire() => state = SessionStatus.guest;
}

/// 로그인 상태가 아니면 null. 로그인, 로그아웃하면 다시 불러온다.
final meProvider = FutureProvider<Me?>((ref) async {
  if (ref.watch(sessionProvider) != SessionStatus.authenticated) return null;
  try {
    return await ref.read(authRepositoryProvider).fetchMe();
  } on ApiException catch (exception) {
    if (exception.code != ApiErrorCode.userNotFound) rethrow;
    await ref.read(tokenStorageProvider).clear();
    ref.read(sessionProvider.notifier).expire();
    return null;
  }
});
