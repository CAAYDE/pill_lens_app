// 화면 2 확인 기록 (시안 A: 위쪽에서 「촬영 기록 / 등록 내역」 전환)
// 등록 내역 탭은 1-2 / 2-1, 촬영 기록 탭은 photo_records_view.dart(복용 기록 API #103).
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/main_tabs.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/spring_tab_builder.dart';
import '../../prescription/presentation/prescription_list_view.dart';
import 'photo_records_view.dart';

enum RecordsTab {
  photo('촬영 기록'),
  prescription('등록 내역');

  const RecordsTab(this.label);

  final String label;

  static RecordsTab fromQuery(String? value) =>
      value == prescription.name ? prescription : photo;
}

class RecordsPage extends StatefulWidget {
  const RecordsPage({
    super.key,
    this.initialTab = RecordsTab.photo,
    this.previousTab,
  });

  final RecordsTab initialTab;
  final AppTab? previousTab;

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
          previousTab: widget.previousTab,
          onTap: (tab) => openAppTab(context, tab, current: AppTab.history),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _RecordsHeader(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s12,
                  AppSpacing.s20,
                  0,
                ),
                child: _TabSwitch(
                  current: _tab,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: PageStorageKey(_tab),
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s12,
                    AppSpacing.s20,
                    AppSpacing.s24 + AppBottomNav.occupiedHeight(context),
                  ),
                  child: switch (_tab) {
                    RecordsTab.photo => const PhotoRecordsView(),
                    RecordsTab.prescription => const PrescriptionListView(),
                  },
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

/// 위쪽 「촬영 기록 / 등록 내역」 전환. 고른 쪽은 바탕색과 굵기가 함께 바뀐다.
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
        borderRadius: BorderRadius.circular(AppRadius.segmentTrack),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - AppSpacing.s4) / 2;
          final travel = width + AppSpacing.s4;
          final radius = BorderRadius.circular(AppRadius.segmentItem);
          return SpringTabBuilder(
            position: current.index.toDouble(),
            builder: (start, end) {
              final left = start * travel;
              final right = end * travel + width;
              return Stack(
                children: [
                  Positioned(
                    left: left,
                    width: (right - left).clamp(0.0, constraints.maxWidth),
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      key: const ValueKey('records-tab-pill'),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: radius,
                        boxShadow: const [AppShadows.segment],
                      ),
                    ),
                  ),
                  Row(
                    spacing: AppSpacing.s4,
                    children: [
                      for (final tab in RecordsTab.values)
                        Expanded(
                          child: Semantics(
                            selected: tab == current,
                            button: true,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: radius,
                                onTap: () => onChanged(tab),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 44,
                                  ),
                                  child: Center(
                                    child: Text(
                                      tab.label,
                                      style: textTheme.labelMedium?.copyWith(
                                        // 캡슐이 글자 중앙을 지날 때 대비를 바꾼다.
                                        color:
                                            (tab == RecordsTab.photo
                                                ? left <= width / 2
                                                : right >= travel + width / 2)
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
                ],
              );
            },
          );
        },
      ),
    );
  }
}
