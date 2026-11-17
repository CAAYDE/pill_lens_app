import '../../prescription/domain/prescription_models.dart';

export '../../prescription/domain/prescription_models.dart'
    show PrescriptionSource;

/// 홈 처방 카드 한 장(1 홈, 1-c). 누르면 [id]의 1-2-C 처방 상세로 간다.
class HomePrescription {
  const HomePrescription({
    required this.id,
    required this.source,
    required this.drugCount,
    required this.date,
    this.pharmacyName,
    this.clinicName,
  });

  factory HomePrescription.from(Prescription prescription) => HomePrescription(
    id: prescription.id,
    source: prescription.source,
    drugCount: prescription.drugs.length,
    date: prescription.date,
    pharmacyName: prescription.pharmacyName,
    clinicName: prescription.clinicName,
  );

  final String id;
  final PrescriptionSource source;
  final int drugCount;

  /// 간편인증은 처방일, 촬영과 직접 입력은 등록일.
  final DateTime? date;
  final String? pharmacyName;
  final String? clinicName;
}

/// 홈 최근 확인 기록 카드 한 장(1-d).
class HomeCheckRecord {
  const HomeCheckRecord({
    required this.takenAt,
    required this.detectedCount,
    required this.identifiedCount,
  }) : assert(identifiedCount <= detectedCount);

  final DateTime takenAt;
  final int detectedCount;
  final int identifiedCount;

  /// 모르는 약 개수. 0이 아니면 카드에서 반드시 따로 알린다(안전 규칙 5).
  int get unknownCount => detectedCount - identifiedCount;
}

class HomeData {
  const HomeData({this.prescriptions = const [], this.records = const []});

  final List<HomePrescription> prescriptions;
  final List<HomeCheckRecord> records;
}
