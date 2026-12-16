import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._client);

  final ApiClient _client;

  Map<String, dynamic> _map(Object? data) => data! as Map<String, dynamic>;

  TokenPair _tokens(Object? data) => TokenPair.fromJson(_map(data));

  CodeSent _codeSent(Object? data) => CodeSent.fromJson(_map(data));

  VerifiedCode _verified(Object? data) => VerifiedCode.fromJson(_map(data));

  @override
  Future<CodeSent> sendSignupCode(String email) => _client.post(
    '/api/auth/email/send-code',
    body: {'email': email},
    skipAuth: true,
    decode: _codeSent,
  );

  @override
  Future<VerifiedCode> verifySignupCode({
    required String email,
    required String code,
  }) => _client.post(
    '/api/auth/email/verify-code',
    body: {'email': email, 'code': code},
    skipAuth: true,
    decode: _verified,
  );

  @override
  Future<TokenPair> signupWithEmail({
    required String email,
    required String password,
    required String name,
    required String emailVerificationToken,
  }) => _client.post(
    '/api/auth/email/signup',
    body: {
      'email': email,
      'password': password,
      'name': name,
      'emailVerificationToken': emailVerificationToken,
    },
    skipAuth: true,
    decode: _tokens,
  );

  @override
  Future<TokenPair> loginWithEmail({
    required String email,
    required String password,
  }) => _client.post(
    '/api/auth/email/login',
    body: {'email': email, 'password': password},
    skipAuth: true,
    decode: _tokens,
  );

  @override
  Future<CodeSent> sendPasswordResetCode(String email) => _client.post(
    '/api/auth/password/send-code',
    body: {'email': email},
    skipAuth: true,
    decode: _codeSent,
  );

  @override
  Future<VerifiedCode> verifyPasswordResetCode({
    required String email,
    required String code,
  }) => _client.post(
    '/api/auth/password/verify-code',
    body: {'email': email, 'code': code},
    skipAuth: true,
    decode: _verified,
  );

  @override
  Future<TokenPair> resetPassword({
    required String email,
    required String newPassword,
    required String resetToken,
  }) => _client.post(
    '/api/auth/password/reset',
    body: {
      'email': email,
      'newPassword': newPassword,
      'resetToken': resetToken,
    },
    skipAuth: true,
    decode: _tokens,
  );

  @override
  Future<SocialLoginResult> loginWithSocial(
    SocialProvider provider,
    String sdkAccessToken,
  ) => _client.post(
    '/api/auth/social/${provider.path}',
    body: {'token': sdkAccessToken},
    skipAuth: true,
    decode: (data) {
      final json = _map(data);
      if (json['status'] == 'LOGGED_IN') {
        return SocialLoggedIn(_tokens(json['tokens']));
      }
      final profile = json['profile'] as Map<String, dynamic>?;
      return SocialSignupRequired(
        signupToken: json['signupToken'] as String,
        profileImageUrl: profile?['profileImageUrl'] as String?,
        suggestedName: profile?['name'] as String?,
      );
    },
  );

  @override
  Future<TokenPair> completeSocialSignup({
    required String signupToken,
    String? name,
  }) => _client.post(
    '/api/auth/social/signup',
    body: {'signupToken': signupToken, 'name': ?name},
    skipAuth: true,
    decode: _tokens,
  );

  @override
  Future<void> logout(String refreshToken) => _client.post<void>(
    '/api/auth/logout',
    body: {'refreshToken': refreshToken},
    skipAuth: true,
    decode: (_) {},
  );

  @override
  Future<Me> fetchMe() =>
      _client.get('/api/users/me', decode: (data) => Me.fromJson(_map(data)));

  @override
  Future<void> uploadProfileImage(Uint8List jpeg) => _client.put<void>(
    '/api/users/me/profile-image',
    body: FormData.fromMap({
      'image': MultipartFile.fromBytes(
        jpeg,
        filename: 'profile.jpg',
        contentType: DioMediaType('image', 'jpeg'),
      ),
    }),
    decode: (_) {},
  );

  @override
  Future<void> deleteProfileImage() =>
      _client.delete<void>('/api/users/me/profile-image', decode: (_) {});

  @override
  Future<void> updateName(String name) => _client.patch<void>(
    '/api/users/me',
    body: {'name': name},
    decode: (_) {},
  );

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _client.put<void>(
    '/api/users/me/password',
    body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    decode: (_) {},
  );

  @override
  Future<void> withdraw() =>
      _client.delete<void>('/api/users/me', decode: (_) {});
}
