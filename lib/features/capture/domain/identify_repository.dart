import '../../../core/image/photo_normalizer.dart';
import 'identify_models.dart';

/// 알약 사진 식별. 실패하면 ApiException을 던진다.
abstract interface class IdentifyRepository {
  /// [candidates]는 내 처방 약의 품목기준코드. 주면 그 안에서 먼저 찾는다(#89).
  Future<IdentifyResult> identify(
    NormalizedPhoto photo, {
    List<String> candidates = const [],
  });
}
