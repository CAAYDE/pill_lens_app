import 'prescription_models.dart';

/// 처방 불러오기에 쓰는 간편인증 앱(06 인증 수단 선택).
enum EasyAuthApp {
  kakao('KAKAO', '카카오'),
  toss('TOSS', '토스'),
  naver('NAVER', '네이버');

  const EasyAuthApp(this.wire, this.label);

  final String wire;
  final String label;
}

/// 인증 요청을 보낸 결과. [expiresInSeconds] 안에 앱에서 승인하고 완료를 불러야 한다.
class EasyAuthStarted {
  const EasyAuthStarted({
    required this.importId,
    required this.expiresInSeconds,
  });

  final String importId;
  final int expiresInSeconds;
}

/// 심평원 「내가 먹는 약! 한눈에」에서 최근 1년 조제 내역을 간편인증으로 불러온다.
/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
///
/// 주민등록번호는 서버도 앱도 저장하지 않는다. 시작과 완료에 한 번씩 보낸다.
abstract interface class PrescriptionImportRepository {
  Future<EasyAuthStarted> start({
    required EasyAuthApp app,
    required String userName,
    required String identity,
    required String phoneNumber,
  });

  /// 아직 승인 전이면 PRESCRIPTION_AUTH_NOT_APPROVED. 서버는 결과를 저장하지 않는다.
  Future<List<Prescription>> complete({
    required String importId,
    required String identity,
  });
}
