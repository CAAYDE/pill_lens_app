// TODO(api): 백엔드 미구현, 계약 확정 후 교체 (확인한 약 저장 API는 #101 결정 뒤)
import '../domain/home_models.dart';
import '../domain/home_repository.dart';

/// 최근 확인 기록(1-d) Figma 예시 값. 처방 카드는 서버 목록을 쓰고 여기서는 기록만 만든다.
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({this.showRecords = false});

  /// 디버그 빌드에서 홈 로고를 길게 누르면 바뀐다(1-d 확인용).
  bool showRecords;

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
  Future<List<HomeCheckRecord>> fetchRecords() async =>
      showRecords ? _records : const [];
}
