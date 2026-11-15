import 'home_models.dart';

/// 홈에 보일 처방 내역과 최근 확인 기록을 가져온다.
abstract interface class HomeRepository {
  Future<HomeData> fetchHome();
}
