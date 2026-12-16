import 'dart:typed_data';

import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/core/storage/app_prefs.dart';
import 'package:pilllens/core/storage/token_storage.dart';
import 'package:pilllens/features/auth/data/social_sign_in_client.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/domain/auth_repository.dart';

ApiException apiError(ApiErrorCode code, [String message = '서버 문구']) =>
    ApiException(code: code, message: message);

class MemoryTokenStorage implements TokenStorage {
  MemoryTokenStorage({this.access, this.refresh});

  String? access;
  String? refresh;

  @override
  Future<String?> readAccessToken() async => access;

  @override
  Future<String?> readRefreshToken() async => refresh;

  @override
  Future<void> save(TokenPair tokens) async {
    access = tokens.accessToken;
    refresh = tokens.refreshToken;
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

class FakeSocialClient implements SocialSignInClient {
  Future<String> Function(SocialProvider provider) onSignIn = (
    provider,
  ) async => 'sdk-token';
  final signedOut = <SocialProvider>[];

  @override
  Future<String> signIn(SocialProvider provider) => onSignIn(provider);

  final unlinked = <SocialProvider>[];

  @override
  Future<void> signOut(SocialProvider provider) async =>
      signedOut.add(provider);

  @override
  Future<void> unlink(SocialProvider provider) async => unlinked.add(provider);
}

class FakeAuthRepository implements AuthRepository {
  static const _tokens = TokenPair(accessToken: 'a', refreshToken: 'r');
  static const _sent = CodeSent(expiresInSeconds: 600);
  static const _verified = VerifiedCode(
    token: 'verified',
    expiresInSeconds: 1800,
  );

  SocialLoginResult socialResult = const SocialLoggedIn(_tokens);

  /// 값을 넣으면 그 호출이 이 예외로 실패한다.
  ApiException? sendCodeError;
  ApiException? verifyError;
  ApiException? signupError;
  ApiException? loginError;
  ApiException? resetError;
  ApiException? updateNameError;
  ApiException? changePasswordError;
  ApiException? withdrawError;

  Me me = const Me(id: 1, name: '김하늘', loginMethods: [LoginMethod.email]);
  Map<String, String>? lastPasswordChange;
  bool withdrawn = false;

  Map<String, String>? lastSignup;
  Map<String, String?>? lastSocialSignup;
  ApiException? socialSignupError;
  Map<String, String>? lastReset;

  Future<T> _answer<T>(ApiException? error, T value) async {
    if (error != null) throw error;
    return value;
  }

  @override
  Future<CodeSent> sendSignupCode(String email) =>
      _answer(sendCodeError, _sent);

  @override
  Future<VerifiedCode> verifySignupCode({
    required String email,
    required String code,
  }) => _answer(verifyError, _verified);

  @override
  Future<TokenPair> signupWithEmail({
    required String email,
    required String password,
    required String name,
    required String emailVerificationToken,
  }) {
    lastSignup = {
      'email': email,
      'password': password,
      'name': name,
      'token': emailVerificationToken,
    };
    return _answer(signupError, _tokens);
  }

  @override
  Future<TokenPair> loginWithEmail({
    required String email,
    required String password,
  }) => _answer(loginError, _tokens);

  @override
  Future<CodeSent> sendPasswordResetCode(String email) =>
      _answer(sendCodeError, _sent);

  @override
  Future<VerifiedCode> verifyPasswordResetCode({
    required String email,
    required String code,
  }) => _answer(verifyError, _verified);

  @override
  Future<TokenPair> resetPassword({
    required String email,
    required String newPassword,
    required String resetToken,
  }) {
    lastReset = {'email': email, 'password': newPassword, 'token': resetToken};
    return _answer(resetError, _tokens);
  }

  @override
  Future<SocialLoginResult> loginWithSocial(
    SocialProvider provider,
    String sdkAccessToken,
  ) async => socialResult;

  @override
  Future<TokenPair> completeSocialSignup({
    required String signupToken,
    String? name,
  }) {
    lastSocialSignup = {'token': signupToken, 'name': name};
    return _answer(socialSignupError, _tokens);
  }

  @override
  Future<void> logout(String refreshToken) async {}

  @override
  Future<Me> fetchMe() async => me;

  @override
  Future<void> uploadProfileImage(Uint8List jpeg) async =>
      _setPhoto('https://example.org/profile.jpg');

  @override
  Future<void> deleteProfileImage() async => _setPhoto(null);

  void _setPhoto(String? url) {
    me = Me(
      id: me.id,
      name: me.name,
      loginMethods: me.loginMethods,
      profileImageUrl: url,
    );
  }

  @override
  Future<void> updateName(String name) async {
    if (updateNameError != null) throw updateNameError!;
    me = Me(
      id: me.id,
      name: name,
      profileImageUrl: me.profileImageUrl,
      loginMethods: me.loginMethods,
    );
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (changePasswordError != null) throw changePasswordError!;
    lastPasswordChange = {'current': currentPassword, 'new': newPassword};
  }

  @override
  Future<void> withdraw() async {
    if (withdrawError != null) throw withdrawError!;
    withdrawn = true;
  }
}
