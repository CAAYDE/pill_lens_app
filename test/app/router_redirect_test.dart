import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/features/auth/presentation/session_controller.dart';

String? redirect(
  SessionStatus status,
  String location, {
  bool splashFinished = true,
  bool justSignedUp = false,
}) => resolveRedirect(
  status: status,
  location: location,
  splashFinished: splashFinished,
  justSignedUp: justSignedUp,
);

void main() {
  test('복원이 끝나도 스플래시 유지 시간 전에는 넘어가지 않는다', () {
    expect(
      redirect(
        SessionStatus.authenticated,
        RoutePaths.splash,
        splashFinished: false,
      ),
      isNull,
    );
  });

  test('복원 중에는 스플래시에 머문다', () {
    expect(redirect(SessionStatus.restoring, RoutePaths.splash), isNull);
    expect(
      redirect(SessionStatus.restoring, RoutePaths.home),
      RoutePaths.splash,
    );
  });

  test('로그인되어 있지 않으면 스플래시에서 시작으로 간다', () {
    expect(redirect(SessionStatus.guest, RoutePaths.splash), RoutePaths.start);
  });

  test('로그인되어 있으면 스플래시에서 홈으로 간다', () {
    expect(
      redirect(SessionStatus.authenticated, RoutePaths.splash),
      RoutePaths.home,
    );
  });

  test('로그인, 약관 동의 화면도 로그인 전용 화면에 들어 있다', () {
    expect(
      RoutePaths.guestOnly,
      containsAll([
        RoutePaths.login,
        RoutePaths.emailTerms,
        RoutePaths.socialTerms,
      ]),
    );
  });

  test('방금 가입했으면 가입 화면에서 05 처방 내역 불러오기로 간다', () {
    for (final location in RoutePaths.guestOnly) {
      expect(
        redirect(SessionStatus.authenticated, location, justSignedUp: true),
        RoutePaths.prescriptionImport,
        reason: location,
      );
    }
  });

  test('로그인이나 재설정으로 들어오면 홈으로 간다', () {
    for (final location in RoutePaths.guestOnly) {
      expect(
        redirect(SessionStatus.authenticated, location),
        RoutePaths.home,
        reason: location,
      );
    }
  });

  test('로그인하지 않으면 홈과 처방 화면에 못 들어가고 시작으로 간다', () {
    expect(redirect(SessionStatus.guest, RoutePaths.home), RoutePaths.start);
    expect(
      redirect(SessionStatus.guest, RoutePaths.prescriptionImport),
      RoutePaths.start,
    );
  });

  test('로그인하지 않아도 가입, 로그인, 약관 화면은 그대로 쓴다', () {
    for (final location in RoutePaths.public) {
      if (location == RoutePaths.splash) continue;
      expect(redirect(SessionStatus.guest, location), isNull, reason: location);
    }
  });

  test('로그인한 채로도 비밀번호 찾기 화면을 쓴다 (3-1-1에서 들어옴)', () {
    for (final location in RoutePaths.passwordReset) {
      expect(
        redirect(SessionStatus.authenticated, location),
        isNull,
        reason: location,
      );
    }
  });

  test('로그인한 사용자는 05와 홈을 그대로 쓴다', () {
    expect(
      redirect(SessionStatus.authenticated, RoutePaths.prescriptionImport),
      isNull,
    );
    expect(redirect(SessionStatus.authenticated, RoutePaths.home), isNull);
  });
}
