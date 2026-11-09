import 'package:shared_preferences/shared_preferences.dart';

enum LoginMethod { email, kakao, naver }

/// 민감하지 않은 기기 설정만 둔다. 토큰, 주민번호, 처방 내역은 여기에 저장하지 않는다.
class AppPrefs {
  AppPrefs(this._prefs);

  static const _lastLoginKey = 'lastLoginMethod';
  static const _startSeenKey = 'startSeen';
  static const _pendingSocialKey = 'pendingSocialLogin';

  final SharedPreferences _prefs;

  LoginMethod? get lastLoginMethod => _parse(_prefs.getString(_lastLoginKey));

  Future<void> setLastLoginMethod(LoginMethod method) =>
      _prefs.setString(_lastLoginKey, method.name);

  /// 첫 실행이면 01 시작, 재방문이면 1 홈으로 보내는 기준.
  bool get startSeen => _prefs.getBool(_startSeenKey) ?? false;

  Future<void> markStartSeen() => _prefs.setBool(_startSeenKey, true);

  /// SDK 로그인을 시작할 때 남기는 표시. 끝나면 지운다.
  /// 앱을 다시 켰을 때 남아 있으면 로그인 중에 앱이 정리됐다는 뜻이다(01-b).
  LoginMethod? get pendingSocialLogin =>
      _parse(_prefs.getString(_pendingSocialKey));

  Future<void> setPendingSocialLogin(LoginMethod method) =>
      _prefs.setString(_pendingSocialKey, method.name);

  Future<void> clearPendingSocialLogin() => _prefs.remove(_pendingSocialKey);

  LoginMethod? _parse(String? name) {
    for (final method in LoginMethod.values) {
      if (method.name == name) return method;
    }
    return null;
  }
}
