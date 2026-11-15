// TODO(api): 백엔드 미구현, 계약 확정 후 교체
import '../../prescription/data/fake_prescription_repository.dart';
import '../domain/home_models.dart';
import '../domain/home_repository.dart';

/// Figma 홈 상태 네 가지. 값은 Figma 예시와 같다.
enum HomeScenario {
  /// 1-b 가입했지만 처방 없음.
  empty(PrescriptionScenario.empty),

  /// 1 간편인증으로 불러온 사람.
  imported(PrescriptionScenario.imported),

  /// 1-c 촬영, 직접 입력으로 등록.
  registered(PrescriptionScenario.registered),

  /// 1-d 기록이 쌓였을 때.
  withRecords(PrescriptionScenario.imported);

  const HomeScenario(this.prescriptions);

  final PrescriptionScenario prescriptions;
}

/// 처방 카드는 [FakePrescriptionRepository]에서 가져와 1-2 처방 내역과 같은 값을 쓴다.
class FakeHomeRepository implements HomeRepository {
  /// [scenario]를 주지 않으면 [prescriptions]의 지금 상태에 맞춘다(처방 상태를 덮어쓰지 않음).
  FakeHomeRepository({
    HomeScenario? scenario,
    FakePrescriptionRepository? prescriptions,
  }) : _prescriptions = prescriptions ?? FakePrescriptionRepository() {
    this.scenario =
        scenario ??
        switch (_prescriptions.scenario) {
          PrescriptionScenario.empty => HomeScenario.empty,
          PrescriptionScenario.imported => HomeScenario.imported,
          PrescriptionScenario.registered => HomeScenario.registered,
        };
  }

  final FakePrescriptionRepository _prescriptions;
  late HomeScenario _scenario;

  HomeScenario get scenario => _scenario;

  /// 디버그에서 홈 상태를 바꾸면 처방 목록 상태도 같이 바뀐다.
  set scenario(HomeScenario value) {
    _scenario = value;
    _prescriptions.scenario = value.prescriptions;
  }

  static final _records = [
    HomeCheckRecord(
      takenAt: DateTime(2026, 12, 18, 10, 59),
      detectedCount: 4,
      identifiedCount: 3,
    ),
    HomeCheckRecord(
      takenAt: DateTime(2026, 12, 11, 8, 12),
      detectedCount: 3,
      identifiedCount: 3,
    ),
  ];

  @override
  Future<HomeData> fetchHome() async {
    final prescriptions = await _prescriptions.fetchPrescriptions();
    return HomeData(
      prescriptions: prescriptions.map(HomePrescription.from).toList(),
      records: _scenario == HomeScenario.withRecords ? _records : const [],
    );
  }
}
