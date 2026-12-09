import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/api_prescription_repository.dart';
import '../domain/prescription_models.dart';
import '../domain/prescription_repository.dart';
import 'easy_auth/easy_auth_flow.dart';

final prescriptionRepositoryProvider = Provider<PrescriptionRepository>(
  (ref) => ApiPrescriptionRepository(ref.watch(apiClientProvider)),
);

/// 서버에 저장된 내 처방. 순서는 서버가 정한 최신순 그대로 쓴다.
/// 홈, 확인 기록의 처방 내역 탭, 촬영 식별 후보(candidates)가 모두 이 목록을 본다.
///
/// 처방은 서버 한 곳에만 있다. 앱 메모리에 따로 쌓아 두던 SessionPrescriptions는 지웠다.
/// 두 곳에 두면 간편인증을 다시 저장해 서버 id가 바뀔 때 앱 쪽 목록과 어긋나고,
/// 화면마다 다른 처방을 보게 된다. 앱에서 정렬도 다시 하지 않는다(서버 순서가 기준).
///
/// 로그인하지 않았으면 비어 있고, 로그아웃하거나 다른 계정으로 로그인하면 다시 읽는다.
/// 09에서 저장한 뒤에는 invalidate해서 새로 읽는다(간편인증을 다시 저장하면 id가 바뀜, #99).
///
/// 실패하면 자동으로 다시 부르지 않는다. 다시 부르는 동안 화면이 빈 채로 있지 않고
/// 「다시 시도」를 보이게 하려고(약품명 검색과 같은 방식).
final prescriptionsProvider = FutureProvider<List<Prescription>>((ref) async {
  if (ref.watch(sessionProvider) != SessionStatus.authenticated) {
    return const [];
  }
  return ref.watch(prescriptionRepositoryProvider).fetchPrescriptions();
}, retry: (retryCount, error) => null);

/// 처방 하나. 09에서 확인 중인(아직 저장 전) 처방이면 그것을, 아니면 서버에서 읽는다.
/// 없거나 옛 id(PRESCRIPTION_NOT_FOUND)면 null. 화면을 떠나면 버려서 다음에 열 때 새로 읽는다.
/// autoDispose로 둔 이유: 계속 들고 있으면 이미 지워진 옛 id의 처방이 상세 화면에 그대로 보인다.
final prescriptionProvider = FutureProvider.autoDispose
    .family<Prescription?, String>((ref, id) {
      if (ref.watch(sessionProvider) != SessionStatus.authenticated) {
        return null;
      }
      final pending = ref.watch(
        prescriptionImportDraftProvider.select((draft) => draft.results),
      );
      for (final item in pending) {
        if (item.id == id) return item;
      }
      return ref.watch(prescriptionRepositoryProvider).fetchPrescription(id);
    }, retry: (retryCount, error) => null);

/// 「2026년 9월 30일」.
String formatKoreanDate(DateTime? date) =>
    date == null ? '조제일 정보 없음' : '${date.year}년 ${date.month}월 ${date.day}일';

/// 「2026.09.30」.
String formatDotDate(DateTime? date) => date == null
    ? '조제일 정보 없음'
    : '${date.year}.${date.month.toString().padLeft(2, '0')}.'
          '${date.day.toString().padLeft(2, '0')}';
