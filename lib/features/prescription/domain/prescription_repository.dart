import 'prescription_models.dart';

/// 내 처방 목록과 처방 하나를 가져온다.
abstract interface class PrescriptionRepository {
  /// 최신순.
  Future<List<Prescription>> fetchPrescriptions();

  /// 없으면 null.
  Future<Prescription?> fetchPrescription(String id);
}
