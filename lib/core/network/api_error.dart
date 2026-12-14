import 'package:dio/dio.dart';

/// Swagger v0.2.0의 error.code. 이후 추가되는 모르는 값은 [unknown]으로 받는다.
/// 주석은 발생 상황과 처리 기준이며, 사용자 안내 문구는 서버 error.message를 사용한다.
enum ApiErrorCode {
  /// 요청 값의 형식·길이·필수 값이 잘못됨. 입력값을 확인한다.
  commonInvalidInput('COMMON_INVALID_INPUT'),

  /// 로그인이 필요한 API의 토큰 누락·만료. 토큰 재발급을 시도한다.
  commonUnauthorized('COMMON_UNAUTHORIZED'),

  /// 현재 사용자에게 해당 리소스에 접근할 권한이 없음.
  commonForbidden('COMMON_FORBIDDEN'),

  /// 요청한 주소 또는 리소스가 없음.
  commonNotFound('COMMON_NOT_FOUND'),

  /// 요청한 HTTP 메서드를 지원하지 않음.
  commonMethodNotAllowed('COMMON_METHOD_NOT_ALLOWED'),

  /// 서버 내부 오류. 잠시 후 다시 시도하도록 안내한다.
  commonInternalError('COMMON_INTERNAL_ERROR'),

  /// 재발급 토큰이 만료되었거나 유효하지 않음. 세션을 정리하고 다시 로그인한다.
  authInvalidRefreshToken('AUTH_INVALID_REFRESH_TOKEN'),

  /// 이메일 로그인 실패. 이메일 존재 여부와 비밀번호 오류를 구분하지 않고 안내한다.
  authInvalidCredentials('AUTH_INVALID_CREDENTIALS'),

  /// 카카오·네이버 SDK 토큰을 확인할 수 없음. 간편로그인을 다시 진행한다.
  authInvalidSocialToken('AUTH_INVALID_SOCIAL_TOKEN'),

  /// 간편로그인 가입용 토큰이 만료되었거나 유효하지 않음. 간편로그인부터 다시 진행한다.
  authInvalidSignupToken('AUTH_INVALID_SIGNUP_TOKEN'),

  /// 서버에서 해당 간편로그인 제공자를 사용할 수 없음.
  authProviderNotConfigured('AUTH_PROVIDER_NOT_CONFIGURED'),

  /// 이메일 인증 요청·가입 시 이미 가입된 이메일임.
  authEmailAlreadyExists('AUTH_EMAIL_ALREADY_EXISTS'),

  /// 비밀번호 재설정·변경 대상 이메일 계정을 찾을 수 없음. 로그인 실패용 코드는 아님.
  authEmailNotFound('AUTH_EMAIL_NOT_FOUND'),

  /// 로그인 후 비밀번호 변경 시 입력한 현재 비밀번호가 틀림. 로그인 실패용 코드는 아님.
  authWrongPassword('AUTH_WRONG_PASSWORD'),

  /// 비밀번호 변경 시 새 비밀번호가 현재 비밀번호와 같음.
  authSamePassword('AUTH_SAME_PASSWORD'),

  /// 처방 불러오기 인증 요청의 휴대폰 번호 형식이 잘못됨.
  phoneInvalidNumber('PHONE_INVALID_NUMBER'),

  /// 품목기준코드에 해당하는 약 상세 정보를 찾을 수 없음.
  catalogNotFound('CATALOG_NOT_FOUND'),

  /// 처방 조회 서비스를 현재 사용할 수 없음. 잠시 후 다시 시도하도록 안내한다.
  prescriptionImportUnavailable('PRESCRIPTION_IMPORT_UNAVAILABLE'),

  /// 오늘 처방 내역 불러오기 횟수를 초과함.
  prescriptionImportLimitExceeded('PRESCRIPTION_IMPORT_LIMIT_EXCEEDED'),

  /// 간편인증 요청이 만료됨. 인증 요청부터 다시 진행한다.
  prescriptionImportExpired('PRESCRIPTION_IMPORT_EXPIRED'),

  /// 간편인증 앱에서 아직 승인하지 않음. 유효 시간 안에서 완료 API를 다시 조회한다.
  prescriptionAuthNotApproved('PRESCRIPTION_AUTH_NOT_APPROVED'),

  /// 이름·주민등록번호·휴대폰 번호가 인증 정보와 일치하지 않음.
  prescriptionIdentityMismatch('PRESCRIPTION_IDENTITY_MISMATCH'),

  /// 처방 조회 처리에 실패함. 불러오기 실패로 안내한다.
  prescriptionImportFailed('PRESCRIPTION_IMPORT_FAILED'),

  /// 저장된 처방이 없거나 내 처방이 아님(상세, 삭제). 간편인증을 다시 저장해 id가 바뀐 경우도 여기에 해당.
  /// 목록을 새로 읽는다.
  prescriptionNotFound('PRESCRIPTION_NOT_FOUND'),

  /// 복용 기록이 없거나 내 기록이 아님(제목 수정, 삭제. 백엔드 #105). 다른 기기에서 이미 지운 경우.
  /// 목록을 새로 읽는다.
  medicationRecordNotFound('MEDICATION_RECORD_NOT_FOUND'),

  /// 이메일 인증번호를 요청하지 않음. 인증번호 발송부터 진행한다.
  emailCodeNotRequested('EMAIL_CODE_NOT_REQUESTED'),

  /// 이메일 인증번호가 만료됨. 인증번호를 다시 요청한다.
  emailCodeExpired('EMAIL_CODE_EXPIRED'),

  /// 입력한 이메일 인증번호가 일치하지 않음.
  emailCodeMismatch('EMAIL_CODE_MISMATCH'),

  /// 이메일 인증번호 입력 횟수를 초과함. 인증번호를 다시 요청한다.
  emailTooManyAttempts('EMAIL_TOO_MANY_ATTEMPTS'),

  /// 이메일 인증번호를 너무 자주 요청함. 잠시 후 다시 요청한다.
  emailSendTooFrequent('EMAIL_SEND_TOO_FREQUENT'),

  /// 오늘 이메일 인증번호 발송 요청 횟수를 초과함.
  emailSendLimitExceeded('EMAIL_SEND_LIMIT_EXCEEDED'),

  /// 인증 메일 발송에 실패함. 잠시 후 다시 시도하도록 안내한다.
  emailSendFailed('EMAIL_SEND_FAILED'),

  /// 이메일 가입·비밀번호 재설정의 인증 토큰이 만료되었거나 유효하지 않음. 다시 인증한다.
  emailVerificationInvalid('EMAIL_VERIFICATION_INVALID'),

  /// 로그인한 사용자에 해당하는 회원 정보를 찾을 수 없음.
  userNotFound('USER_NOT_FOUND'),

  /// 프로필 사진 업로드 형식이 잘못됨. JPG·PNG·WebP 이미지를 사용한다.
  fileInvalidImage('FILE_INVALID_IMAGE'),

  /// 업로드 파일이 5MB를 초과함. 프로필 사진·알약 식별 업로드에서 사용한다.
  fileTooLarge('FILE_TOO_LARGE'),

  /// 알약 식별용 사진을 읽을 수 없음. 사진을 다시 찍도록 안내한다.
  identifyImageInvalid('IDENTIFY_IMAGE_INVALID'),

  /// 알약 사진 식별 처리에 실패함. 잠시 후 다시 시도하도록 안내한다.
  identifyFailed('IDENTIFY_FAILED'),

  /// 알약 식별 서비스를 현재 사용할 수 없음.
  identifyUnavailable('IDENTIFY_UNAVAILABLE'),

  /// 서버의 알약 식별 처리 시간이 초과됨. 앱의 네트워크 타임아웃과 구분한다.
  identifyTimeout('IDENTIFY_TIMEOUT'),

  // 서버 에러 코드와 별도로 앱에서 사용하는 네트워크 오류·미지원 코드.
  /// 앱 내부 코드: 서버 응답 없는 연결 오류·타임아웃. 처방 인증 대기 중에는 재시도한다.
  network('NETWORK'),

  /// 앱 내부 코드: 미지원 서버 코드 또는 해석할 수 없는 오류 응답.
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
