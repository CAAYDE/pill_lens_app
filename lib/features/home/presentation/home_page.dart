// 화면 1 홈 (1, 1-b, 1-c, 1-d). 마이페이지 말고는 누르면 가는 화면이 아직 없다.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/main_tabs.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_toast.dart';
import '../../prescription/presentation/prescription_providers.dart';
import '../data/fake_home_repository.dart';
import '../domain/home_models.dart';
import 'home_providers.dart';
import 'widgets/home_sections.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  /// 연결할 화면이 생기기 전까지 누르면 보이는 안내.
  static const pendingMessage = '준비 중이에요';

  void _pending(BuildContext context) => showAppToast(context, pendingMessage);

  /// 홈에서 뒤로 가기를 누르면 바로 닫지 않고 한 번 물어본다.
  Future<void> _confirmExit(BuildContext context) async {
    final exit = await showAppConfirmDialog(
      context,
      title: '앱을 종료할까요?',
      message: '종료해도 로그인과 기록은 그대로 남아 있어요.',
      confirmLabel: '종료',
    );
    if (exit) await SystemNavigator.pop();
  }

  /// 디버그 빌드 전용. Fake 데이터의 홈 상태를 다음 것으로 바꾼다.
  void _cycleScenario(BuildContext context, WidgetRef ref) {
    final repository = ref.read(homeRepositoryProvider);
    if (repository is! FakeHomeRepository) return;
    const all = HomeScenario.values;
    repository.scenario = all[(repository.scenario.index + 1) % all.length];
    ref
      ..invalidate(homeDataProvider)
      ..invalidate(prescriptionsProvider);
    showAppToast(context, '홈 상태: ${repository.scenario.name}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeDataProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit(context);
      },
      child: _scaffold(context, ref, home),
    );
  }

  Widget _scaffold(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<HomeData> home,
  ) {
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      extendBody: true,
      bottomNavigationBar: AppBottomNav(
        current: AppTab.home,
        onTap: (tab) => openAppTab(context, tab, current: AppTab.home),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _HomeHeader(
              onMyPage: () => context.pushNamed(Routes.myPage),
              onLogoLongPress: kDebugMode
                  ? () => _cycleScenario(context, ref)
                  : null,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  top: 12,
                  bottom: 24 + AppBottomNav.occupiedHeight(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 24,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: HomeHeroCard(
                        onTap: () => context.pushNamed(Routes.capture),
                      ),
                    ),
                    ...switch (home) {
                      AsyncData(:final value) => _sections(context, value),
                      AsyncError() => [
                        _LoadFailed(
                          onRetry: () => ref.invalidate(homeDataProvider),
                        ),
                      ],
                      _ => const <Widget>[],
                    },
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, HomeData data) {
    void pending() => _pending(context);
    void openPrescriptions() => context.goNamed(
      Routes.records,
      queryParameters: {'tab': 'prescription'},
    );
    void addPrescription() => context.pushNamed(Routes.prescriptionAdd);
    final prescriptions = data.prescriptions;
    // 간편인증으로 불러온 처방이 하나도 없으면 「등록한 약」으로 부른다(1-c).
    final imported = prescriptions.any(
      (item) => item.source == PrescriptionSource.easyAuth,
    );

    return [
      if (data.records.isNotEmpty)
        _Section(
          title: HomeSectionTitle(
            title: '최근 확인 기록',
            onTap: () => context.goNamed(Routes.records),
          ),
          child: HomeCardRow(
            children: [
              for (final record in data.records)
                HomeCheckRecordCard(record: record, onTap: pending),
            ],
          ),
        ),
      if (prescriptions.isEmpty)
        _Section(
          title: const HomeSectionTitle(title: '처방 내역'),
          child: HomeRegisterPrescriptionCard(onTap: addPrescription),
        )
      else
        _Section(
          title: HomeSectionTitle(
            title: imported ? '처방 내역' : '등록한 약',
            onTap: openPrescriptions,
          ),
          child: HomeCardRow(
            children: [
              for (final prescription in prescriptions)
                HomePrescriptionCard(
                  prescription: prescription,
                  onTap: () => context.pushNamed(
                    Routes.prescriptionDetail,
                    pathParameters: {'id': prescription.id},
                  ),
                ),
              HomeAddPrescriptionCard(onTap: addPrescription),
            ],
          ),
        ),
    ];
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final Widget title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [title, child],
    );
  }
}

/// 홈 상단 줄: 로고, 「알약렌즈」, 마이페이지 버튼.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onMyPage, this.onLogoLongPress});

  final VoidCallback onMyPage;
  final VoidCallback? onLogoLongPress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 20, right: 11),
      decoration: const BoxDecoration(
        color: AppColors.bgSurface,
        border: Border(bottom: BorderSide(color: AppColors.lineDefault)),
      ),
      child: Row(
        children: [
          GestureDetector(
            onLongPress: onLogoLongPress,
            child: Image.asset(
              'assets/images/app_logo.png',
              width: 36,
              height: 36,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 25),
          const Expanded(
            child: Text(
              '알약렌즈',
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 19,
                height: 27.6 / 19,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '마이페이지',
            child: InkResponse(
              radius: 22,
              onTap: onMyPage,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: SvgPicture.asset(
                    'assets/icons/mypage.svg',
                    width: 26,
                    height: 26,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        spacing: 4,
        children: [
          Text(
            '처방 내역과 기록을 불러오지 못했어요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
