import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/network/api_client.dart';
import 'package:pilllens/features/auth/data/api_auth_repository.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';

void main() {
  test('소셜 가입과 내 정보의 사진 URL을 읽고 image 필드로 업로드 및 삭제한다', () async {
    const url = 'https://example.org/profile.jpg';
    final requests = <RequestOptions>[];
    final dio = createDio('https://example.org');
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'success': true,
                'data': {
                  'id': 1,
                  'profileImageUrl': url,
                  'status': 'SIGNUP_REQUIRED',
                  'signupToken': 'token',
                  'profile': {'profileImageUrl': url},
                },
              },
            ),
          );
        },
      ),
    );
    final repo = ApiAuthRepository(ApiClient(dio));
    final signup = await repo.loginWithSocial(SocialProvider.kakao, 'access');
    expect((signup as SocialSignupRequired).profileImageUrl, url);
    expect((await repo.fetchMe()).profileImageUrl, url);
    await repo.uploadProfileImage(Uint8List.fromList([1, 2, 3]));
    expect(requests.last.method, 'PUT');
    expect(requests.last.path, '/api/users/me/profile-image');
    final file = (requests.last.data as FormData).files.single;
    expect(file.key, 'image');
    expect(file.value.contentType.toString(), 'image/jpeg');
    await repo.deleteProfileImage();
    expect(requests.last.method, 'DELETE');
    expect(requests.last.path, '/api/users/me/profile-image');
  });
}
