import 'prescription_models.dart';

/// 서버에 저장된 내 처방(백엔드 #96, #98, 연동 가이드 #99).
/// 실패하면 ApiException을 던진다. 화면은 error.code로 분기한다.
abstract interface class PrescriptionRepository {
  /// 최신순(조제일, 없으면 등록일). 조제일을 모르는 간편인증 처방은 맨 뒤. 순서는 서버가 정한다.
  Future<List<Prescription>> fetchPrescriptions();

  /// 내 처방이 아니거나 없으면(PRESCRIPTION_NOT_FOUND) null.
  /// 간편인증을 다시 저장하면 id가 바뀌어 옛 id는 여기서 null이 된다.
  Future<Prescription?> fetchPrescription(String id);

  /// 09에서 남긴 처방을 한 번에 저장하고, 저장된 처방을 요청 순서대로 돌려준다.
  ///
  /// - 간편인증: 서버가 최근 1년(오늘 - 1년부터) 간편인증 처방을 지우고 이번 것으로 바꾼다. id가 바뀐다
  /// - 처방전 촬영, 직접 입력: 추가만 한다. 서버는 중복을 확인하지 않는다(#55)
  Future<List<Prescription>> savePrescriptions(
    List<Prescription> prescriptions,
  );

  /// 처방과 그 안의 약을 지운다. 없으면 PRESCRIPTION_NOT_FOUND.
  Future<void> deletePrescription(String id);
}
