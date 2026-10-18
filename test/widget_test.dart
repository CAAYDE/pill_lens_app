import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/dev/social_login_test_page.dart';

void main() {
  testWidgets('간편로그인 테스트 화면에 버튼 3개가 보인다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SocialLoginTestPage()));

    expect(find.text('카카오로 로그인'), findsOneWidget);
    expect(find.text('네이버로 로그인'), findsOneWidget);
    expect(find.text('구글로 로그인'), findsOneWidget);
  });
}
