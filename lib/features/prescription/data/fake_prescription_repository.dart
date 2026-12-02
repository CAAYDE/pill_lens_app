// TODO(api): 백엔드 미구현, 계약 확정 후 교체 (처방 저장, 조회 API는 #55, #46 결정 대기)
import '../domain/prescription_models.dart';
import '../domain/prescription_repository.dart';

/// 처방 상태 세 가지. 홈 디버그 상태(1-b, 1, 1-c)와 함께 바뀐다.
enum PrescriptionScenario {
  /// 1-2-e 처방 없음.
  empty,

  /// 1-2 간편인증으로 불러온 처방 세 건.
  imported,

  /// 처방전 촬영으로 등록한 처방 한 건.
  registered,
}

/// Figma 1-2, 1-2-C, 1-2-A 예시 값. 약 이름은 Figma처럼 자리 표시로 둔다.
class FakePrescriptionRepository implements PrescriptionRepository {
  FakePrescriptionRepository({this.scenario = PrescriptionScenario.empty});

  PrescriptionScenario scenario;

  static final sep30 = Prescription(
    id: 'rx-20260930',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 9, 30),
    pharmacyName: '희남약국',
    clinicName: '헥토의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 C]',
        effect: '해열, 진통',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 3,
        ingredients: '아세트아미노펜 500mg',
        // 개발 서버 카탈로그의 실제 코드(타이레놀8시간이알서방정, 연령금기 DUR 있음). 11/16 Swagger 검색으로 확인.
        itemSeq: '202200407',
      ),
      PrescribedDrug(
        name: '[약 이름 E]',
        // 타이레놀정500밀리그람. DUR 없음 화면(1-1-3-2) 확인용.
        itemSeq: '202106092',
        dosePerTime: '1정',
        timesPerDay: 2,
        days: 3,
      ),
      PrescribedDrug(
        name: '[약 이름 F]',
        dosePerTime: '0.5정',
        timesPerDay: 1,
        days: 3,
      ),
    ],
  );

  static final sep12 = Prescription(
    id: 'rx-20260912',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 9, 12),
    pharmacyName: '가온약국',
    clinicName: '한빛의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 G]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
    ],
  );

  static final aug21 = Prescription(
    id: 'rx-20260821',
    source: PrescriptionSource.easyAuth,
    date: DateTime(2026, 8, 21),
    pharmacyName: '늘봄약국',
    clinicName: '온유의원',
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 H]',
        dosePerTime: '1정',
        timesPerDay: 2,
        days: 7,
      ),
    ],
  );

  static final oct29Photo = Prescription(
    id: 'rx-20261029',
    source: PrescriptionSource.photo,
    date: DateTime(2026, 10, 29),
    drugs: const [
      PrescribedDrug(
        name: '[약 이름 A]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
      PrescribedDrug(
        name: '[약 이름 B]',
        dosePerTime: '1정',
        timesPerDay: 3,
        days: 5,
      ),
      PrescribedDrug(name: '[약 이름 D]'),
    ],
  );

  static final _all = [oct29Photo, sep30, sep12, aug21];

  @override
  Future<List<Prescription>> fetchPrescriptions() async => switch (scenario) {
    PrescriptionScenario.empty => const [],
    PrescriptionScenario.imported => [sep30, sep12, aug21],
    PrescriptionScenario.registered => [oct29Photo],
  };

  /// 상태와 상관없이 예시 처방은 모두 찾을 수 있다.
  @override
  Future<Prescription?> fetchPrescription(String id) async {
    for (final prescription in _all) {
      if (prescription.id == id) return prescription;
    }
    return null;
  }

  @override
  Future<List<Prescription>> savePrescriptions(List<Prescription> items) =>
      throw UnimplementedError();

  @override
  Future<void> deletePrescription(String id) => throw UnimplementedError();
}
