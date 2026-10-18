// 임시: 간편로그인 키 발급 확인용 테스트 화면 (화면 ID 없음, 실제 00-A 아님)
// SDK 로그인 → 받은 토큰을 /api/auth/social/{provider}로 보내 서버 응답을 확인한다.
// 확인이 끝나면 00-A 로그인 화면 구현 때 삭제한다.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

class SocialLoginTestPage extends StatefulWidget {
  const SocialLoginTestPage({super.key});

  @override
  State<SocialLoginTestPage> createState() => _SocialLoginTestPageState();
}

class _SocialLoginTestPageState extends State<SocialLoginTestPage> {
  final _dio = Dio(
    BaseOptions(
      baseUrl: _apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      responseType: ResponseType.json,
      // 4xx/5xx도 예외 대신 봉투를 그대로 받아 error.code를 보여준다.
      validateStatus: (_) => true,
    ),
  );
  final _logs = <String>[];
  bool _busy = false;

  void _log(String message) {
    setState(() => _logs.insert(0, message));
  }

  Future<void> _run(String provider, Future<String> Function() getToken) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _log('[$provider] SDK 로그인 시작');
      final token = await getToken();
      // 토큰 원문은 화면·로그에 남기지 않는다.
      _log('[$provider] SDK 토큰 받음 (길이 ${token.length})');

      final res = await _dio.post<Map<String, dynamic>>(
        '/api/auth/social/$provider',
        data: {'token': token},
      );
      final body = res.data;
      if (body?['success'] == true) {
        final data = body!['data'] as Map<String, dynamic>;
        _log('[$provider] 서버 성공 (HTTP ${res.statusCode}): ${data['status']}');
      } else {
        final error = body?['error'] as Map<String, dynamic>?;
        _log(
          '[$provider] 서버 실패 (HTTP ${res.statusCode}): '
          '${error?['code']} / ${error?['message']}',
        );
      }
    } catch (e) {
      _log('[$provider] 오류: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<String> _kakaoToken() async {
    final OAuthToken token = await isKakaoTalkInstalled()
        ? await UserApi.instance.loginWithKakaoTalk()
        : await UserApi.instance.loginWithKakaoAccount();
    return token.accessToken;
  }

  Future<String> _naverToken() async {
    final result = await FlutterNaverLogin.logIn();
    if (result.status != NaverLoginStatus.loggedIn) {
      throw Exception('네이버 로그인 실패: ${result.status} ${result.errorMessage ?? ''}');
    }
    final token = await FlutterNaverLogin.getCurrentAccessToken();
    return token.accessToken;
  }

  Future<String> _googleToken() async {
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw Exception('구글 ID token이 비어 있음');
    return idToken;
  }

  Future<void> _logoutAll() async {
    try {
      await UserApi.instance.logout();
    } catch (_) {}
    try {
      await FlutterNaverLogin.logOut();
    } catch (_) {}
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    _log('SDK 3종 로그아웃');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('간편로그인 테스트 (임시)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('서버: ${_apiBaseUrl.isEmpty ? '(API_BASE_URL 없음)' : _apiBaseUrl}'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : () => _run('kakao', _kakaoToken),
              child: const Text('카카오로 로그인'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : () => _run('naver', _naverToken),
              child: const Text('네이버로 로그인'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : () => _run('google', _googleToken),
              child: const Text('구글로 로그인'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : _logoutAll,
              child: const Text('SDK 로그아웃 (다시 테스트용)'),
            ),
            const Divider(height: 32),
            Expanded(
              child: ListView(
                children: [for (final line in _logs) SelectableText(line)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
