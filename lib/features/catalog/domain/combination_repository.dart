/// 병용금기 대조(`POST /api/catalog/combination-check`, 서버 #91, 정리 #95).
/// 서버는 병용금기로 등록된 두 약의 쌍만 주고, 문구는 앱이 정한다.
abstract interface class CombinationRepository {
  /// 한 사진에 같이 찍힌 약끼리 기간 없이 대조한다. [itemSeqs]는 2~200개.
  /// 돌려받는 쌍이 비어도 「안전」이 아니다. 일반명코드가 없는 약은 대조되지 않는다(#95).
  Future<List<(String, String)>> checkTogether(List<String> itemSeqs);
}
