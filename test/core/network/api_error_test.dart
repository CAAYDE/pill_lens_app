import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/core/network/api_error.dart';

void main() {
  // /v3/api-docs v0.2.0 (2026-11-17): 공통 설명 및 API별 Responses의 코드.
  const documentedCodes = [
    'AUTH_EMAIL_ALREADY_EXISTS',
    'AUTH_EMAIL_NOT_FOUND',
    'AUTH_INVALID_CREDENTIALS',
    'AUTH_INVALID_REFRESH_TOKEN',
    'AUTH_INVALID_SIGNUP_TOKEN',
    'AUTH_INVALID_SOCIAL_TOKEN',
    'AUTH_PROVIDER_NOT_CONFIGURED',
    'AUTH_SAME_PASSWORD',
    'AUTH_WRONG_PASSWORD',
    'CATALOG_NOT_FOUND',
    'COMMON_FORBIDDEN',
    'COMMON_INTERNAL_ERROR',
    'COMMON_INVALID_INPUT',
    'COMMON_METHOD_NOT_ALLOWED',
    'COMMON_NOT_FOUND',
    'COMMON_UNAUTHORIZED',
    'EMAIL_CODE_EXPIRED',
    'EMAIL_CODE_MISMATCH',
    'EMAIL_CODE_NOT_REQUESTED',
    'EMAIL_SEND_FAILED',
    'EMAIL_SEND_LIMIT_EXCEEDED',
    'EMAIL_SEND_TOO_FREQUENT',
    'EMAIL_TOO_MANY_ATTEMPTS',
    'EMAIL_VERIFICATION_INVALID',
    'FILE_INVALID_IMAGE',
    'FILE_TOO_LARGE',
    'IDENTIFY_FAILED',
    'IDENTIFY_IMAGE_INVALID',
    'IDENTIFY_TIMEOUT',
    'IDENTIFY_UNAVAILABLE',
    // 복용 기록 제목 수정, 삭제(백엔드 #105, 12/12).
    'MEDICATION_RECORD_NOT_FOUND',
    'PHONE_INVALID_NUMBER',
    'PRESCRIPTION_AUTH_NOT_APPROVED',
    'PRESCRIPTION_IDENTITY_MISMATCH',
    'PRESCRIPTION_IMPORT_EXPIRED',
    'PRESCRIPTION_IMPORT_FAILED',
    'PRESCRIPTION_IMPORT_LIMIT_EXCEEDED',
    'PRESCRIPTION_IMPORT_UNAVAILABLE',
    // 처방 상세, 삭제(백엔드 #96, 12/1 d4b5910 ErrorCode).
    'PRESCRIPTION_NOT_FOUND',
    'USER_NOT_FOUND',
  ];

  test(
    'all Swagger error codes are recognized and preserve server messages',
    () {
      for (final wire in documentedCodes) {
        final exception = ApiException.fromEnvelope({
          'success': false,
          'data': null,
          'error': {'code': wire, 'message': '서버 안내: $wire'},
        }, 400);
        expect(exception.code, isNot(ApiErrorCode.unknown), reason: wire);
        expect(exception.code.wire, wire);
        expect(exception.message, '서버 안내: $wire');
      }
      expect(
        ApiErrorCode.values
            .where(
              (code) =>
                  code != ApiErrorCode.network && code != ApiErrorCode.unknown,
            )
            .map((code) => code.wire),
        unorderedEquals(documentedCodes),
      );
    },
  );

  test('future server codes fall back to unknown and retain the message', () {
    final exception = ApiException.fromEnvelope({
      'error': {'code': 'FUTURE_ERROR', 'message': '새 서버 안내'},
    }, 500);
    expect(exception.code, ApiErrorCode.unknown);
    expect(exception.message, '새 서버 안내');
    expect(exception.statusCode, 500);
  });

  test('connection errors and client timeouts remain local network errors', () {
    for (final type in [
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      final exception = ApiException.fromDio(
        DioException(
          requestOptions: RequestOptions(
            path: '/api/prescriptions/import/id/complete',
          ),
          type: type,
        ),
      );
      expect(exception.code, ApiErrorCode.network);
    }
  });

  test(
    'server identification timeout stays distinct from a network timeout',
    () {
      final exception = ApiException.fromDio(
        DioException(
          requestOptions: RequestOptions(path: '/api/pills/identify'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/api/pills/identify'),
            statusCode: 504,
            data: {
              'error': {
                'code': 'IDENTIFY_TIMEOUT',
                'message': '잠시 후 다시 시도해 주세요.',
              },
            },
          ),
        ),
      );
      expect(exception.code, ApiErrorCode.identifyTimeout);
      expect(exception.statusCode, 504);
    },
  );
}
