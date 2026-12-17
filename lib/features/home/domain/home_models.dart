import '../../prescription/domain/prescription_models.dart';
import '../../records/domain/medication_record.dart';

export '../../prescription/domain/prescription_models.dart'
    show PrescriptionSource;

/// 홈 처방 카드 한 장(1 홈, 1-c). 누르면 [id]의 1-2-C 처방 상세로 간다.
class HomePrescription {
  const HomePrescription({
    required this.id,
    required this.source,
    required this.drugCount,
    required this.date,
    required this.hasPrescribedDate,
    this.pharmacyName,
    this.clinicName,
  });

  factory HomePrescription.from(Prescription prescription) => HomePrescription(
    id: prescription.id,
    source: prescription.source,
    drugCount: prescription.drugs.length,
    date: prescription.date,
    hasPrescribedDate: prescription.hasPrescribedDate,
    pharmacyName: prescription.pharmacyName,
    clinicName: prescription.clinicName,
  );

  final String id;
  final PrescriptionSource source;
  final int drugCount;

  final bool hasPrescribedDate;
  final DateTime? date;
  final String? pharmacyName;
  final String? clinicName;
}

class HomeData {
  const HomeData({this.prescriptions = const [], this.records = const []});

  final List<HomePrescription> prescriptions;

  /// 최근 확인 기록(1-d). 확인한 약만 들어 있다(복용 기록 API #103).
  final List<MedicationRecord> records;
}
