import 'home_models.dart';

/// 홈 최근 확인 기록(1-d)을 가져온다. 처방 카드는 서버 처방 목록(prescriptionsProvider)을 쓴다.
abstract interface class HomeRepository {
  /// 최신순.
  Future<List<HomeCheckRecord>> fetchRecords();
}
