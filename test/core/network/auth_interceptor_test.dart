import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/network/api_client.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/core/network/auth_interceptor.dart';

import '../../support/fakes.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _reply(int status, Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _ok(Object? data) =>
    _reply(200, {'success': true, 'data': data, 'error': null});

ResponseBody _fail(int status, String code) => _reply(status, {
  'success': false,
  'data': null,
  'error': {'code': code, 'message': '서버 문구'},
});

final _newTokens = {'accessToken': 'new-a', 'refreshToken': 'new-r'};

class _Harness {
  _Harness({
    required this.api,
    required Future<ResponseBody> Function(RequestOptions) refresh,
  }) {
    final dio = createDio('http://test');
    final refreshDio = createDio('http://test');
    dio.httpClientAdapter = _FakeAdapter(api);
    refreshDio.httpClientAdapter = _FakeAdapter((options) {
      refreshCalls++;
      return refresh(options);
    });
    dio.interceptors.add(
      AuthInterceptor(
        dio: dio,
        refreshDio: refreshDio,
        storage: storage,
        onSessionExpired: () => expired++,
      ),
    );
    client = ApiClient(dio);
  }

  final Future<ResponseBody> Function(RequestOptions) api;
  final storage = MemoryTokenStorage(access: 'old-a', refresh: 'old-r');
  late final ApiClient client;
  int refreshCalls = 0;
  int expired = 0;

  Future<String> me() => client.get('/me', decode: (data) => data! as String);
}

Future<ResponseBody> Function(RequestOptions) _acceptsOnly(String token) =>
    (options) async => options.headers['Authorization'] == 'Bearer $token'
    ? _ok('hello')
    : _fail(401, 'COMMON_UNAUTHORIZED');

void main() {
  test('요청에 access 토큰을 붙인다', () async {
    late RequestOptions seen;
    final harness = _Harness(
      api: (options) async {
        seen = options;
        return _ok('hello');
      },
      refresh: (_) async => _ok(_newTokens),
    );

    await harness.me();

    expect(seen.headers['Authorization'], 'Bearer old-a');
  });

  test('skipAuth 요청에는 토큰을 붙이지 않는다', () async {
    late RequestOptions seen;
    final harness = _Harness(
      api: (options) async {
        seen = options;
        return _ok(null);
      },
      refresh: (_) async => _ok(_newTokens),
    );

    await harness.client.post<void>('/login', skipAuth: true, decode: (_) {});

    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('만료되면 refresh하고 새 토큰으로 다시 요청하며 두 토큰을 모두 바꾼다', () async {
    final harness = _Harness(
      api: _acceptsOnly('new-a'),
      refresh: (options) async {
        expect((options.data as Map)['refreshToken'], 'old-r');
        return _ok(_newTokens);
      },
    );

    expect(await harness.me(), 'hello');
    expect(harness.refreshCalls, 1);
    expect(harness.storage.access, 'new-a');
    expect(harness.storage.refresh, 'new-r');
  });

  test('COMMON_UNAUTHORIZED가 아닌 401은 refresh하지 않는다', () async {
    final harness = _Harness(
      api: (_) async => _fail(401, 'AUTH_INVALID_CREDENTIALS'),
      refresh: (_) async => _ok(_newTokens),
    );

    await expectLater(
      harness.me(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          ApiErrorCode.authInvalidCredentials,
        ),
      ),
    );
    expect(harness.refreshCalls, 0);
  });

  test('동시에 여러 요청이 만료돼도 refresh는 한 번만 돈다', () async {
    final gate = Completer<void>();
    final harness = _Harness(
      api: _acceptsOnly('new-a'),
      refresh: (_) async {
        await gate.future;
        return _ok(_newTokens);
      },
    );

    final calls = [harness.me(), harness.me(), harness.me()];
    await pumpEventQueue();
    gate.complete();

    expect(await Future.wait(calls), ['hello', 'hello', 'hello']);
    expect(harness.refreshCalls, 1);
  });

  test('refresh 토큰이 무효면 토큰을 지우고 세션 만료를 알린다', () async {
    final harness = _Harness(
      api: _acceptsOnly('new-a'),
      refresh: (_) async => _fail(401, 'AUTH_INVALID_REFRESH_TOKEN'),
    );

    await expectLater(harness.me(), throwsA(isA<ApiException>()));

    expect(harness.expired, 1);
    expect(harness.storage.refresh, isNull);
  });

  test('refresh가 네트워크 오류면 로그인을 풀지 않는다', () async {
    final harness = _Harness(
      api: _acceptsOnly('new-a'),
      refresh: (options) async => throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      ),
    );

    await expectLater(harness.me(), throwsA(isA<ApiException>()));

    expect(harness.expired, 0);
    expect(harness.storage.refresh, 'old-r');
  });

  test('다시 요청해도 만료면 반복하지 않는다', () async {
    final harness = _Harness(
      api: (_) async => _fail(401, 'COMMON_UNAUTHORIZED'),
      refresh: (_) async => _ok(_newTokens),
    );

    await expectLater(harness.me(), throwsA(isA<ApiException>()));

    expect(harness.refreshCalls, 1);
  });

  test('모르는 에러 코드도 서버 문구를 그대로 준다', () async {
    final harness = _Harness(
      api: (_) async => _fail(400, 'SOMETHING_NEW'),
      refresh: (_) async => _ok(_newTokens),
    );

    await expectLater(
      harness.me(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', ApiErrorCode.unknown)
            .having((e) => e.message, 'message', '서버 문구'),
      ),
    );
  });
}
