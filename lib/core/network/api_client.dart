import 'package:dio/dio.dart';

import 'api_error.dart';
import 'auth_interceptor.dart';

Dio createDio(String baseUrl) => Dio(
  BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
    responseType: ResponseType.json,
  ),
);

/// 봉투 {success, data, error}를 풀어 data만 돌려주고, 실패는 [ApiException]으로 던진다.
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    required T Function(Object? data) decode,
  }) => _send(decode, () => _dio.get<Object?>(path, queryParameters: query));

  /// [skipAuth]가 true면 토큰을 붙이지 않고 refresh도 하지 않는다.
  /// [receiveTimeout]은 처방 불러오기처럼 서버가 오래 기다리는 호출에만 늘린다.
  /// [sendTimeout]은 사진처럼 큰 본문을 올릴 때 쓴다.
  Future<T> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool skipAuth = false,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    required T Function(Object? data) decode,
  }) => _send(
    decode,
    () => _dio.post<Object?>(
      path,
      data: body,
      queryParameters: query,
      options: Options(
        extra: {AuthInterceptor.skipAuthKey: skipAuth},
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    ),
  );

  Future<T> patch<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send(decode, () => _dio.patch<Object?>(path, data: body));

  Future<T> put<T>(
    String path, {
    Object? body,
    required T Function(Object? data) decode,
  }) => _send(decode, () => _dio.put<Object?>(path, data: body));

  Future<T> delete<T>(
    String path, {
    required T Function(Object? data) decode,
  }) => _send(decode, () => _dio.delete<Object?>(path));

  Future<T> _send<T>(
    T Function(Object? data) decode,
    Future<Response<Object?>> Function() request,
  ) async {
    final Response<Object?> response;
    try {
      response = await request();
    } on DioException catch (exception) {
      throw ApiException.fromDio(exception);
    }
    final body = response.data;
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw ApiException.fromEnvelope(body, response.statusCode);
    }
    return decode(body['data']);
  }
}
