import 'package:pilllens/core/storage/token_storage.dart';
import 'package:pilllens/features/auth/data/social_sign_in_client.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/domain/auth_repository.dart';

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

  @override
  Future<void> signOut(SocialProvider provider) async =>
      signedOut.add(provider);
}

/// 소셜 로그인과 내 정보만 답한다. 다른 호출은 테스트에서 쓰지 않는다.
class FakeAuthRepository implements AuthRepository {
  SocialLoginResult socialResult = const SocialLoggedIn(
    TokenPair(accessToken: 'a', refreshToken: 'r'),
  );

  @override
  Future<SocialLoginResult> loginWithSocial(
    SocialProvider provider,
    String sdkAccessToken,
  ) async => socialResult;

  @override
  Future<Me> fetchMe() async => const Me(id: 1, name: '김하늘');

  @override
  Future<void> logout(String refreshToken) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
