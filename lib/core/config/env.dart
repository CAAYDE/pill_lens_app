// 값은 --dart-define-from-file=env/dev.json 으로 주입한다. 소스에 넣지 않는다.
abstract final class Env {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const kakaoNativeAppKey = String.fromEnvironment(
    'KAKAO_NATIVE_APP_KEY',
  );
}
