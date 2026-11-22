import 'package:dio/dio.dart';

import '../storage/token_storage.dart';
import 'api_error.dart';

/// 요청에 access 토큰을 붙이고, 토큰이 만료되면 refresh 후 한 번 다시 요청한다.
///
/// refresh는 error.code가 COMMON_UNAUTHORIZED일 때만 돌린다. 로그인 실패, 가입 토큰 만료도
/// 401이라 상태코드로 판단하면 안 된다. refresh 토큰은 회전 방식이라 두 번 돌면 두 번째가
/// 무조건 실패하므로 동시에 여러 요청이 실패해도 한 번만 돌린다.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._dio,
    required this._refreshDio,
    required this._storage,
    required this._onSessionExpired,
  });

  static const skipAuthKey = 'skipAuth';
  static const _retriedKey = 'authRetried';
  static const _authorization = 'Authorization';

  final Dio _dio;
  final Dio _refreshDio;
  final TokenStorage _storage;
  final void Function() _onSessionExpired;

  Future<_RefreshResult>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuthKey] != true) {
      final accessToken = await _storage.readAccessToken();
      if (accessToken != null) {
        options.headers[_authorization] = 'Bearer $accessToken';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final isExpired =
        ApiException.fromDio(err).code == ApiErrorCode.commonUnauthorized;
    if (!isExpired ||
        options.extra[skipAuthKey] == true ||
        options.extra[_retriedKey] == true) {
      handler.next(err);
      return;
    }

    // 이 요청이 실패하는 사이 다른 요청이 이미 토큰을 바꿨으면 refresh 없이 다시 보낸다.
    final current = await _storage.readAccessToken();
    final sent = options.headers[_authorization];
    final alreadyRefreshed = current != null && sent != 'Bearer $current';
    if (!alreadyRefreshed && await _refreshOnce() != _RefreshResult.refreshed) {
      handler.next(err);
      return;
    }

    options.extra[_retriedKey] = true;
    // 한 번 보낸 FormData(사진 업로드)는 다시 보낼 수 없어 복사본으로 바꾼다.
    final data = options.data;
    if (data is FormData) options.data = data.clone();
    try {
      handler.resolve(await _dio.fetch<Object?>(options));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<_RefreshResult> _refreshOnce() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<_RefreshResult> _refresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null) {
      return _expire();
    }
    try {
      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/api/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      await _storage.save(
        TokenPair.fromJson(response.data!['data'] as Map<String, dynamic>),
      );
      return _RefreshResult.refreshed;
    } on DioException catch (exception) {
      if (ApiException.fromDio(exception).code ==
          ApiErrorCode.authInvalidRefreshToken) {
        return _expire();
      }
      // 네트워크 오류로는 로그인을 풀지 않는다.
      return _RefreshResult.failed;
    }
  }

  Future<_RefreshResult> _expire() async {
    await _storage.clear();
    _onSessionExpired();
    return _RefreshResult.expired;
  }
}

enum _RefreshResult { refreshed, expired, failed }
