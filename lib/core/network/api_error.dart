import 'package:dio/dio.dart';

/// 서버 error.code. 백엔드가 코드를 계속 추가하므로 모르는 값은 [unknown]으로 받는다.
enum ApiErrorCode {
  commonInvalidInput('COMMON_INVALID_INPUT'),
  commonUnauthorized('COMMON_UNAUTHORIZED'),
  authInvalidRefreshToken('AUTH_INVALID_REFRESH_TOKEN'),
  authInvalidCredentials('AUTH_INVALID_CREDENTIALS'),
  authInvalidSocialToken('AUTH_INVALID_SOCIAL_TOKEN'),
  authInvalidSignupToken('AUTH_INVALID_SIGNUP_TOKEN'),
  authProviderNotConfigured('AUTH_PROVIDER_NOT_CONFIGURED'),
  authEmailAlreadyExists('AUTH_EMAIL_ALREADY_EXISTS'),
  authEmailNotFound('AUTH_EMAIL_NOT_FOUND'),
  authWrongPassword('AUTH_WRONG_PASSWORD'),
  authSamePassword('AUTH_SAME_PASSWORD'),
  phoneInvalidNumber('PHONE_INVALID_NUMBER'),
  catalogNotFound('CATALOG_NOT_FOUND'),
  prescriptionImportUnavailable('PRESCRIPTION_IMPORT_UNAVAILABLE'),
  prescriptionImportLimitExceeded('PRESCRIPTION_IMPORT_LIMIT_EXCEEDED'),
  prescriptionImportExpired('PRESCRIPTION_IMPORT_EXPIRED'),
  prescriptionAuthNotApproved('PRESCRIPTION_AUTH_NOT_APPROVED'),
  prescriptionIdentityMismatch('PRESCRIPTION_IDENTITY_MISMATCH'),
  prescriptionImportFailed('PRESCRIPTION_IMPORT_FAILED'),
  emailCodeNotRequested('EMAIL_CODE_NOT_REQUESTED'),
  emailCodeExpired('EMAIL_CODE_EXPIRED'),
  emailCodeMismatch('EMAIL_CODE_MISMATCH'),
  emailTooManyAttempts('EMAIL_TOO_MANY_ATTEMPTS'),
  emailSendTooFrequent('EMAIL_SEND_TOO_FREQUENT'),
  emailSendLimitExceeded('EMAIL_SEND_LIMIT_EXCEEDED'),
  emailSendFailed('EMAIL_SEND_FAILED'),
  emailVerificationInvalid('EMAIL_VERIFICATION_INVALID'),
  userNotFound('USER_NOT_FOUND'),
  network('NETWORK'),
  unknown('UNKNOWN');

  const ApiErrorCode(this.wire);

  final String wire;

  static ApiErrorCode fromWire(String? wire) =>
      values.firstWhere((code) => code.wire == wire, orElse: () => unknown);
}

class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  factory ApiException.fromEnvelope(Object? body, int? statusCode) {
    final error = body is Map<String, dynamic> ? body['error'] : null;
    if (error is! Map<String, dynamic>) {
      return ApiException(
        code: ApiErrorCode.unknown,
        message: _fallbackMessage,
        statusCode: statusCode,
      );
    }
    return ApiException(
      code: ApiErrorCode.fromWire(error['code'] as String?),
      // 모르는 코드여도 서버 문구는 그대로 보여 준다.
      message: error['message'] as String? ?? _fallbackMessage,
      statusCode: statusCode,
    );
  }

  factory ApiException.fromDio(DioException exception) {
    final response = exception.response;
    if (response == null) {
      return const ApiException(
        code: ApiErrorCode.network,
        message: '인터넷 연결을 확인해 주세요',
      );
    }
    return ApiException.fromEnvelope(response.data, response.statusCode);
  }

  static const _fallbackMessage = '잠시 후 다시 시도해 주세요';

  final ApiErrorCode code;

  /// 사용자에게 그대로 보여 줘도 되는 문구.
  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException(${code.wire}, $statusCode)';
}
