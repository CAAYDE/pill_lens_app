// 화면 2 확인 기록 (시안 A: 위쪽에서 「촬영 기록 / 처방 내역」 전환)
// 처방 내역 탭은 1-2 / 2-1. 촬영 기록 탭은 식별(AI)이 준비되기 전이라 자리만 둔다.
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/main_tabs.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../prescription/presentation/prescription_list_view.dart';

enum RecordsTab {
  photo('촬영 기록'),
  prescription('처방 내역');

  const RecordsTab(this.label);

  final String label;

  static RecordsTab fromQuery(String? value) =>
      value == prescription.name ? prescription : photo;
}

class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key, this.initialTab = RecordsTab.photo});

  final RecordsTab initialTab;

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  late RecordsTab _tab = widget.initialTab;

  @override
  void didUpdateWidget(RecordsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 다른 곳에서 탭을 지정해 다시 들어오면 그 탭을 보인다.
    if (oldWidget.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // 탭 화면이라 뒤로 가면 홈으로 돌아간다. 위에 쌓여 들어온 경우에는 그대로 닫는다.
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.goNamed(Routes.home);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgSurface,
        extendBody: true,
        bottomNavigationBar: AppBottomNav(
          current: AppTab.history,
          onTap: (tab) => openAppTab(context, tab, current: AppTab.history),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _RecordsHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s12,
                    AppSpacing.s20,
                    AppSpacing.s24 + AppBottomNav.occupiedHeight(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s12,
                    children: [
                      _TabSwitch(
                        current: _tab,
                        onChanged: (tab) => setState(() => _tab = tab),
                      ),
                      switch (_tab) {
                        RecordsTab.photo => const _PhotoRecordsPending(),
                        RecordsTab.prescription => const PrescriptionListView(),
                      },
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordsHeader extends StatelessWidget {
  const _RecordsHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.only(left: 20, right: 11),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                '확인 기록',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '마이페이지',
            child: InkResponse(
              radius: 22,
              onTap: () => context.pushNamed(Routes.myPage),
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

/// 위쪽 「촬영 기록 / 처방 내역」 전환. 고른 쪽은 바탕색과 굵기가 함께 바뀐다.
class _TabSwitch extends StatelessWidget {
  const _TabSwitch({required this.current, required this.onChanged});

  final RecordsTab current;
  final ValueChanged<RecordsTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: AppColors.brandSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: AppSpacing.s4,
        children: [
          for (final tab in RecordsTab.values)
            Expanded(
              child: Semantics(
                selected: tab == current,
                button: true,
                child: Material(
                  color: tab == current
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onChanged(tab),
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        child: Text(
                          tab.label,
                          style: textTheme.labelMedium?.copyWith(
                            color: tab == current
                                ? AppColors.onBrand
                                : AppColors.textSecondary,
                            fontWeight: tab == current
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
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

/// 촬영 기록 탭 자리. 알약 식별(AI)이 준비되면 2-2 촬영 기록으로 바꾼다.
class _PhotoRecordsPending extends StatelessWidget {
  const _PhotoRecordsPending();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        border: Border.all(color: AppColors.lineDefault),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        spacing: AppSpacing.s12,
        children: [
          Text(
            '촬영 기록은 준비 중이에요',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            '알약을 찍어 확인하면 여기에 날짜별로 남아요.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
