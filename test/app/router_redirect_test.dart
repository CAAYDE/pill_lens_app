import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/router.dart';
import 'package:pilllens/features/auth/presentation/session_controller.dart';

String? redirect(
  SessionStatus status,
  String location, {
  bool startSeen = false,
  bool interrupted = false,
  bool splashFinished = true,
}) => resolveRedirect(
  status: status,
  location: location,
  startSeen: startSeen,
  hasInterruptedLogin: interrupted,
  splashFinished: splashFinished,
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

  test('첫 실행이면 시작, 재방문이면 홈으로 간다', () {
    expect(redirect(SessionStatus.guest, RoutePaths.splash), RoutePaths.start);
    expect(
      redirect(SessionStatus.guest, RoutePaths.splash, startSeen: true),
      RoutePaths.home,
    );
  });

  test('로그인 중에 앱이 정리됐으면 재방문이어도 시작으로 간다', () {
    expect(
      redirect(
        SessionStatus.guest,
        RoutePaths.splash,
        startSeen: true,
        interrupted: true,
      ),
      RoutePaths.start,
    );
  });

  test('로그인되어 있으면 스플래시에서 홈으로 간다', () {
    expect(
      redirect(SessionStatus.authenticated, RoutePaths.splash),
      RoutePaths.home,
    );
  });

  test('로그인되면 시작, 가입, 재설정 화면에서 나온다', () {
    for (final location in RoutePaths.guestOnly) {
      expect(
        redirect(SessionStatus.authenticated, location),
        afterAuthLocation,
        reason: location,
      );
    }
  });

  test('둘러보는 사용자는 홈과 가입 화면을 그대로 쓴다', () {
    expect(redirect(SessionStatus.guest, RoutePaths.home), isNull);
    expect(redirect(SessionStatus.guest, RoutePaths.emailSignup), isNull);
  });
}
