import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilllens/app/app.dart';
import 'package:pilllens/app/providers.dart';
import 'package:pilllens/app/theme/app_text_styles.dart';
import 'package:pilllens/core/network/api_error.dart';
import 'package:pilllens/core/storage/app_prefs.dart';
import 'package:pilllens/core/widgets/profile_avatar.dart';
import 'package:pilllens/features/auth/domain/auth_models.dart';
import 'package:pilllens/features/auth/presentation/password/password_email_page.dart';
import 'package:pilllens/features/auth/presentation/password/password_new_page.dart';
import 'package:pilllens/features/home/presentation/home_page.dart';
import 'package:pilllens/features/mypage/presentation/login_method_row.dart';
import 'package:pilllens/features/mypage/presentation/my_page.dart';
import 'package:pilllens/features/mypage/presentation/password_change_page.dart';
import 'package:pilllens/features/mypage/presentation/profile_edit_page.dart';
import 'package:pilllens/features/onboarding/presentation/start_page.dart';
import 'package:pilllens/features/onboarding/presentation/terms_page.dart';
import 'package:pilllens/features/prescription/presentation/easy_auth/easy_auth_flow.dart';
import 'package:pilllens/features/prescription/presentation/prescription_providers.dart';
import 'package:pilllens/features/records/presentation/record_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fakes.dart';
import '../../support/record_fakes.dart';
import '../../support/prescription_fakes.dart';

class _Setup {
  _Setup(this.repository, this.social, this.storage);

  final FakeAuthRepository repository;
  final FakeSocialClient social;
  final MemoryTokenStorage storage;
}

/// 로그인된 채로 앱을 띄우고 홈에서 마이페이지로 들어간다.
Future<_Setup> _openMyPage(
  WidgetTester tester, {
  LoginMethod method = LoginMethod.email,
  String? photo,
  Uint8List? selectedPhoto,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'lastLoginMethod': method.name});
  final prefs = await SharedPreferences.getInstance();
  final repository = FakeAuthRepository()
    ..me = Me(
      profileImageUrl: photo,
      id: 1,
      name: '김하늘',
      loginMethods: [method],
    );
  final social = FakeSocialClient();
  final storage = MemoryTokenStorage(refresh: 'r');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (selectedPhoto != null)
          profilePhotoPickerProvider.overrideWithValue(
            (_) async => selectedPhoto,
          ),
        splashMinDurationProvider.overrideWithValue(Duration.zero),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(storage),
        socialSignInClientProvider.overrideWithValue(social),
        authRepositoryProvider.overrideWithValue(repository),
        medicationRecordRepositoryProvider.overrideWithValue(
          MemoryMedicationRecordRepository(),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          MemoryPrescriptionRepository(SamplePrescriptions.imported),
        ),
      ],
      child: const PillLensApp(),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('마이페이지'));
  await tester.pumpAndSettle();
  expect(find.byType(MyPage), findsOneWidget);
  return _Setup(repository, social, storage);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader(AppTextStyles.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansKR-Regular.ttf'));
    await font.load();
  });

  testWidgets('작은 화면에서도 글자 크기를 즉시 조절하고 저장 및 초기화한다', (tester) async {
    await _openMyPage(tester, size: const Size(360, 640));
    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final rect = tester.getRect(slider);
    await tester.dragFrom(
      rect.centerLeft + const Offset(24, 0),
      Offset(rect.width, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('150%'), findsOneWidget);
    expect(MediaQuery.textScalerOf(tester.element(slider)).scale(20), 30);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('textPercent'), 150);
    final next = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(next.dispose);
    expect(next.read(textPercentProvider), 150);
    await _tap(tester, '기본값');
    expect(find.text('100%'), findsOneWidget);
    expect(prefs.getInt('textPercent'), 100);
  });

  for (final method in LoginMethod.values) {
    testWidgets('마이페이지와 프로필 수정에 ${method.name} 로그인 아이콘을 표시한다', (tester) async {
      await _openMyPage(tester, method: method);
      final icon = switch (method) {
        LoginMethod.email => find.byIcon(Icons.mail_outline_rounded),
        LoginMethod.kakao => find.byType(SvgPicture),
        LoginMethod.naver => find.text('N'),
      };
      final marker = find.descendant(
        of: find.byType(LoginMethodRow),
        matching: icon,
      );
      expect(marker, findsOneWidget);
      await _tap(tester, '프로필 수정');
      expect(marker, findsOneWidget);
    });
  }

  for (final size in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('이름, 로그인 수단, 메뉴를 보인다 (3) ${size.width.toInt()}', (
      tester,
    ) async {
      await _openMyPage(tester, size: size);

      expect(find.text('김하늘'), findsOneWidget);
      expect(find.text('이름은 언제든 바꿀 수 있어요.'), findsNothing);
      expect(find.text('프로필 수정에서 이름 변경'), findsNothing);
      expect(find.text('로그인 수단'), findsNothing);
      expect(find.text('이메일'), findsOneWidget);
      final avatar = tester.getRect(find.byType(ProfileAvatar));
      final name = tester.getRect(find.text('김하늘'));
      final method = tester.getRect(find.byType(LoginMethodRow));
      expect(method.left, name.left);
      expect(method.top, greaterThan(name.bottom));
      expect(method.bottom, lessThanOrEqualTo(avatar.bottom));
      for (final menu in ['프로필 수정', '처방 추가', '로그아웃']) {
        expect(find.text(menu), findsOneWidget);
      }
      // 처방 내역은 확인 기록 탭에서 본다(11/25 메뉴 삭제).
      expect(find.text('처방 내역'), findsNothing);
    });
  }

  testWidgets('뒤로 가면 홈으로 돌아간다', (tester) async {
    await _openMyPage(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('앱을 종료할까요?'), findsNothing);
  });

  testWidgets('약관 및 정책을 누르면 약관 화면이 열린다', (tester) async {
    await _openMyPage(tester);
    await _tap(tester, '약관 및 정책');
    expect(find.byType(TermsPage), findsOneWidget);
  });

  group('로그아웃 (3-2)', () {
    testWidgets('취소하면 그대로 있다', (tester) async {
      final setup = await _openMyPage(tester);
      await _tap(tester, '로그아웃');
      expect(find.text('로그아웃할까요?'), findsOneWidget);

      await _tap(tester, '취소');
      expect(find.byType(MyPage), findsOneWidget);
      expect(setup.storage.refresh, 'r');
    });

    testWidgets('확인하면 토큰을 지우고 시작 화면으로 간다', (tester) async {
      final setup = await _openMyPage(tester);
      await _tap(tester, '로그아웃');
      await _tap(tester, '로그아웃');

      expect(find.byType(StartPage), findsOneWidget);
      expect(find.text('로그아웃했어요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(tester, '시작하기');
      expect(find.text('카카오 로그인'), findsOneWidget);
      expect(find.text('최근 로그인'), findsOneWidget);
      expect(find.byKey(const ValueKey('recent-login-outline')), findsOneWidget);
      expect(setup.storage.refresh, isNull);
    });

    testWidgets('로그아웃하면 처방 목록과 확인 중이던 값을 비운다', (tester) async {
      await _openMyPage(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MyPage)),
      );
      expect(await container.read(prescriptionsProvider.future), hasLength(3));
      container
          .read(prescriptionImportDraftProvider.notifier)
          .begin(fromOnboarding: false);
      container
          .read(prescriptionImportDraftProvider.notifier)
          .completed(SamplePrescriptions.imported);

      await _tap(tester, '로그아웃');
      await _tap(tester, '로그아웃');

      expect(find.byType(StartPage), findsOneWidget);
      expect(await container.read(prescriptionsProvider.future), isEmpty);
      expect(container.read(prescriptionImportDraftProvider).results, isEmpty);
    });
  });

  group('회원 탈퇴 (3-3)', () {
    testWidgets('확인하면 서버에서 지우고 소셜 연동을 끊은 뒤 시작 화면으로 간다', (tester) async {
      final setup = await _openMyPage(tester, method: LoginMethod.kakao);
      await _tap(tester, '회원 탈퇴');
      expect(find.text('회원 탈퇴할까요?'), findsOneWidget);
      expect(find.textContaining('되돌릴 수 없어요'), findsOneWidget);

      await _tap(tester, '탈퇴하기');

      expect(setup.repository.withdrawn, isTrue);
      expect(setup.social.unlinked, [SocialProvider.kakao]);
      expect(setup.storage.refresh, isNull);
      expect(find.byType(StartPage), findsOneWidget);
      // 서버는 탈퇴하면 처방도 지운다(#57). 앱에 남은 목록도 비운다.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StartPage)),
      );
      expect(await container.read(prescriptionsProvider.future), isEmpty);
      expect(container.read(appPrefsProvider).lastLoginMethod, isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(tester, '시작하기');
      expect(find.text('카카오 로그인'), findsOneWidget);
      expect(find.text('최근 로그인'), findsNothing);
      expect(find.byKey(const ValueKey('recent-login-outline')), findsNothing);
    });

    testWidgets('서버 호출이 실패하면 로그인을 유지한다', (tester) async {
      final setup = await _openMyPage(tester);
      setup.repository.withdrawError = apiError(ApiErrorCode.network, '연결 실패');
      await _tap(tester, '회원 탈퇴');
      await _tap(tester, '탈퇴하기');

      expect(find.byType(MyPage), findsOneWidget);
      expect(find.text('연결 실패'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lastLoginMethod'), 'email');
      expect(setup.storage.refresh, 'r');
    });
  });

  group('프로필 수정 (3-1)', () {
    testWidgets('앨범에서 고른 사진은 이름 변경 없이 저장할 수 있다', (tester) async {
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      final setup = await _openMyPage(tester, selectedPhoto: bytes);
      await _tap(tester, '프로필 수정');
      await tester.tap(find.byTooltip('프로필 사진 변경'));
      await tester.pumpAndSettle();
      await _tap(tester, '앨범에서 선택');
      expect(setup.repository.me.profileImageUrl, isNull);
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage),
        findsOneWidget,
      );
      await _tap(tester, '저장하기');
      expect(setup.repository.me.profileImageUrl, isNotNull);
      expect(setup.repository.me.name, '김하늘');
      expect(find.byType(MyPage), findsOneWidget);
    });

    testWidgets('사진 메뉴에서 취소하면 변경되지 않고 기본 이미지는 저장 후에만 반영된다', (tester) async {
      const url = 'https://example.org/user.jpg';
      final setup = await _openMyPage(tester, photo: url);
      await _tap(tester, '프로필 수정');
      Future<void> openMenu() async {
        await tester.tap(find.byTooltip('프로필 사진 변경'));
        await tester.pumpAndSettle();
      }

      await openMenu();
      expect(find.text('앨범에서 선택'), findsOneWidget);
      expect(find.text('카메라로 촬영'), findsOneWidget);
      await _tap(tester, '취소');
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '저장하기'))
            .onPressed,
        isNull,
      );
      await openMenu();
      await _tap(tester, '기본 이미지로 변경');
      expect(setup.repository.me.profileImageUrl, url);
      await _tap(tester, '저장하기');
      expect(setup.repository.me.profileImageUrl, isNull);
      expect(find.byType(MyPage), findsOneWidget);
    });

    testWidgets('이름을 바꿔 저장하면 마이페이지에 새 이름이 보인다', (tester) async {
      await _openMyPage(tester);
      await _tap(tester, '프로필 수정');
      expect(find.byType(ProfileEditPage), findsOneWidget);

      FilledButton save() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '저장하기'),
      );
      // 바꾼 것이 없으면 저장할 수 없다.
      expect(save().onPressed, isNull);

      await _fill(tester, '이름', '하늘');
      expect(save().onPressed, isNotNull);
      await _tap(tester, '저장하기');

      expect(find.byType(MyPage), findsOneWidget);
      expect(find.text('하늘'), findsOneWidget);
      expect(find.text('이름을 바꿨어요'), findsOneWidget);
    });

    testWidgets('이름을 비우면 안내가 뜨고 저장 버튼이 꺼진다 (3-1-b)', (tester) async {
      await _openMyPage(tester);
      await _tap(tester, '프로필 수정');
      await _fill(tester, '이름', '');

      expect(find.text('이름을 1자 이상 입력해 주세요.'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '저장하기'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('소셜로 가입한 계정에는 비밀번호 수정이 없다', (tester) async {
      await _openMyPage(tester, method: LoginMethod.naver);
      await _tap(tester, '프로필 수정');

      expect(find.text('네이버'), findsOneWidget);
      expect(find.text('비밀번호 수정'), findsNothing);
    });
  });

  group('비밀번호 수정 (3-1-1)', () {
    Future<_Setup> open(WidgetTester tester) async {
      final setup = await _openMyPage(tester);
      await _tap(tester, '프로필 수정');
      await _tap(tester, '비밀번호 수정');
      expect(find.byType(PasswordChangePage), findsOneWidget);
      return setup;
    }

    // 화면 제목도 「비밀번호 수정」이라 버튼을 골라서 누른다.
    Future<void> submit(WidgetTester tester) async {
      final button = find.widgetWithText(FilledButton, '비밀번호 수정');
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> fillAll(
      WidgetTester tester, {
      String confirm = 'newpass123',
    }) async {
      await _fill(tester, '현재 비밀번호', 'oldpass123');
      await _fill(tester, '새 비밀번호', 'newpass123');
      await _fill(tester, '새 비밀번호 확인', confirm);
    }

    testWidgets('바꾸면 토큰을 지우고 시작 화면에서 다시 로그인하게 한다', (tester) async {
      final setup = await open(tester);
      await fillAll(tester);
      await submit(tester);

      expect(setup.repository.lastPasswordChange, {
        'current': 'oldpass123',
        'new': 'newpass123',
      });
      expect(setup.storage.refresh, isNull);
      expect(find.byType(StartPage), findsOneWidget);
      expect(find.textContaining('다시 로그인해 주세요'), findsOneWidget);
    });

    testWidgets('현재 비밀번호가 틀리면 그 칸에 알려 준다 (3-1-1a)', (tester) async {
      final setup = await open(tester);
      setup.repository.changePasswordError = apiError(
        ApiErrorCode.authWrongPassword,
      );
      await fillAll(tester);
      await submit(tester);

      expect(find.text('현재 비밀번호가 맞지 않아요.'), findsOneWidget);
      expect(find.byType(PasswordChangePage), findsOneWidget);
      expect(setup.storage.refresh, 'r');
    });

    testWidgets('비밀번호를 잊었으면 로그인한 채로 재설정하고 3-1로 돌아온다', (tester) async {
      final setup = await open(tester);
      final link = find.text('현재 비밀번호를 잊으셨나요?');
      await tester.ensureVisible(link);
      await tester.pump();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.byType(PasswordEmailPage), findsOneWidget);
      expect(find.text('비밀번호 수정으로 돌아가기'), findsOneWidget);

      // 이메일은 비어 있고 직접 입력한다.
      await _fill(tester, '이메일 주소', 'haneul@email.com');
      await tester.tap(find.text('인증번호 받기'));
      // 인증번호 화면의 1초 타이머 때문에 pumpAndSettle 대신 시간을 지정한다.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.byType(TextField), '481927');
      await tester.pump();
      await tester.tap(find.text('확인하고 새 비밀번호 정하기'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PasswordNewPage), findsOneWidget);

      await _fill(tester, '새 비밀번호', 'newpass123');
      await _fill(tester, '새 비밀번호 확인', 'newpass123');
      await tester.tap(find.text('비밀번호 바꾸기'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileEditPage), findsOneWidget);
      expect(find.text('비밀번호를 바꿨어요'), findsOneWidget);
      expect(setup.repository.lastReset?['email'], 'haneul@email.com');
      expect(setup.storage.refresh, 'r');
    });

    testWidgets('새 비밀번호 두 칸이 다르면 보내지 않는다', (tester) async {
      final setup = await open(tester);
      await fillAll(tester, confirm: 'other1234');
      await submit(tester);

      expect(find.text('비밀번호가 서로 달라요.'), findsOneWidget);
      expect(setup.repository.lastPasswordChange, isNull);
    });
  });
}
