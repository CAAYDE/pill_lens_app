import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';

enum AppTab { home, capture, history }

/// Figma 「떠 있는 탭 바」(T1 캡슐). 홈, 가운데 촬영, 확인 기록 세 칸.
/// Scaffold의 bottomNavigationBar에 넣고 extendBody를 켜서 내용 위에 띄운다.
class AppBottomNav extends StatefulWidget {
  const AppBottomNav({
    super.key,
    required this.current,
    required this.onTap,
    this.previousTab,
  });

  /// 지금 화면의 탭. 촬영은 선택 상태가 없다.
  final AppTab current;
  final ValueChanged<AppTab> onTap;

  /// 이전 화면에서 탭 전환으로 들어온 경우의 캡슐 시작 위치.
  final AppTab? previousTab;

  static const _sideMargin = 16.0;
  static const _bottomGap = 28.0;

  /// 칸 위아래 여백(캡슐 68 - 칸 56).
  static const _barPadding = 12.0;

  /// 탭 이름은 시스템 글자 크기를 1.3배까지만 따른다(11/27). 아이콘이 함께 있어 알아볼 수 있고,
  /// 더 키우면 캡슐이 화면을 많이 가리고 「확인 기록」이 잘린다. 다른 화면 글자는 제한 없음.
  static const maxLabelScale = 1.3;

  static TextScaler _labelScaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxLabelScale);

  /// 칸 높이. 기본 56(Figma)이고, 탭 이름이 커진 만큼 늘어난다(1.3배면 62).
  static double _itemHeight(BuildContext context) => math.max(
    _TabItem.baseHeight,
    (_TabItem.cameraCircle +
            _TabItem.gap +
            _labelScaler(context).scale(_TabItem.labelSize) *
                _TabItem.labelLineHeight)
        .ceilToDouble(),
  );

  /// 캡슐 높이. 기본 68, 1.3배 이상이면 74.
  static double barHeight(BuildContext context) =>
      _itemHeight(context) + _barPadding;

  /// 탭 바가 가리는 높이. 스크롤 내용의 아래 여백에 더한다.
  static double occupiedHeight(BuildContext context) =>
      barHeight(context) + _bottomMargin(context);

  static double _bottomMargin(BuildContext context) =>
      math.max(_bottomGap, MediaQuery.viewPaddingOf(context).bottom + 8);

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav>
    with TickerProviderStateMixin {
  late final _leftEdge = AnimationController.unbounded(
    vsync: this,
    value: _position(widget.previousTab ?? widget.current),
  );
  late final _rightEdge = AnimationController.unbounded(
    vsync: this,
    value: _position(widget.previousTab ?? widget.current),
  );

  static double _position(AppTab tab) => tab.index / (AppTab.values.length - 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.previousTab != null || MediaQuery.disableAnimationsOf(context)) {
      _movePill();
    }
  }

  @override
  void didUpdateWidget(AppBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current) _movePill();
  }

  void _movePill() {
    final target = _position(widget.current);
    if (MediaQuery.disableAnimationsOf(context)) {
      _leftEdge.value = target;
      _rightEdge.value = target;
      return;
    }

    // Tab Pill by DesignBookmark: the leading edge pulls the trailing edge.
    const leading = SpringDescription(mass: 1, stiffness: 620, damping: 40);
    const trailing = SpringDescription(mass: 1, stiffness: 170, damping: 19);
    final movingRight = target > (_leftEdge.value + _rightEdge.value) / 2;

    void move(AnimationController edge, SpringDescription spring) {
      if (edge.value == target && !edge.isAnimating) return;
      edge.animateWith(
        SpringSimulation(spring, edge.value, target, edge.velocity),
      );
    }

    move(_leftEdge, movingRight ? trailing : leading);
    move(_rightEdge, movingRight ? leading : trailing);
  }

  @override
  void dispose() {
    _leftEdge.dispose();
    _rightEdge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barHeight = AppBottomNav.barHeight(context);
    final itemHeight = AppBottomNav._itemHeight(context);
    final labelScaler = AppBottomNav._labelScaler(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppBottomNav._sideMargin,
        0,
        AppBottomNav._sideMargin,
        AppBottomNav._bottomMargin(context),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(barHeight / 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x24000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(barHeight / 2),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              height: barHeight,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              color: AppColors.bgSurface.withValues(alpha: 0.9),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final barWidth = constraints.maxWidth;
                  final tabWidth = math.min(
                    _TabItem._width,
                    barWidth / AppTab.values.length,
                  );
                  final travel = barWidth - tabWidth;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: Listenable.merge([_leftEdge, _rightEdge]),
                        builder: (context, _) {
                          final left = _leftEdge.value.clamp(0.0, 1.0) * travel;
                          final right =
                              _rightEdge.value.clamp(0.0, 1.0) * travel +
                              tabWidth;
                          return Positioned(
                            left: left,
                            width: math.max(0.0, right - left),
                            height: itemHeight,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: AppColors.primaryTint,
                                  borderRadius: BorderRadius.circular(
                                    itemHeight / 2,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _TabItem(
                            label: '홈',
                            asset: 'assets/icons/tab_home.svg',
                            height: itemHeight,
                            textScaler: labelScaler,
                            selected: widget.current == AppTab.home,
                            onTap: () => widget.onTap(AppTab.home),
                          ),
                          _TabItem(
                            label: '촬영',
                            asset: 'assets/icons/tab_camera.svg',
                            height: itemHeight,
                            textScaler: labelScaler,
                            emphasized: true,
                            onTap: () => widget.onTap(AppTab.capture),
                          ),
                          _TabItem(
                            label: '확인 기록',
                            asset: 'assets/icons/tab_history.svg',
                            height: itemHeight,
                            textScaler: labelScaler,
                            selected: widget.current == AppTab.history,
                            onTap: () => widget.onTap(AppTab.history),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.asset,
    required this.onTap,
    required this.height,
    required this.textScaler,
    this.selected = false,
    this.emphasized = false,
  });

  final String label;
  final String asset;
  final VoidCallback onTap;
  final double height;
  final TextScaler textScaler;
  final bool selected;

  /// 가운데 촬영 버튼. 아이콘이 인디고 원 안에 들어간다.
  final bool emphasized;

  static const _width = 108.0;
  static const baseHeight = 56.0;
  static const cameraCircle = 36.0;
  static const gap = 2.0;
  static const labelSize = 14.0;
  static const labelLineHeight = 18 / 14;

  @override
  Widget build(BuildContext context) {
    final active = selected || emphasized;
    final color = active ? AppColors.primary : AppColors.textSecondary;
    final radius = BorderRadius.circular(height / 2);

    return Flexible(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              width: _width,
              height: height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: gap,
                children: [
                  if (emphasized)
                    Container(
                      width: cameraCircle,
                      height: cameraCircle,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: SvgPicture.asset(asset, width: 20, height: 20),
                    )
                  else
                    SvgPicture.asset(
                      asset,
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                    ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: textScaler,
                    style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: labelSize,
                      height: labelLineHeight,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
