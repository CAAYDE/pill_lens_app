import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import 'dev/social_login_test_page.dart';

// 키는 --dart-define-from-file=env/dev.json 으로 주입한다. 소스에 넣지 않는다.
const _kakaoNativeAppKey = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');
const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 키가 비어 있으면 해당 SDK 초기화를 건너뛴다.
  if (_kakaoNativeAppKey.isNotEmpty) {
    KakaoSdk.init(nativeAppKey: _kakaoNativeAppKey);
  }
  if (_googleServerClientId.isNotEmpty) {
    await GoogleSignIn.instance.initialize(serverClientId: _googleServerClientId);
  }
  runApp(const PillLensApp());
}

class PillLensApp extends StatelessWidget {
  const PillLensApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: '알약렌즈',
      // 임시: 간편로그인 키 확인이 끝나면 실제 라우터로 교체
      home: SocialLoginTestPage(),
    );
  }
}
