import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';

enum AppTab { home, capture, history }

/// Figma 「떠 있는 탭 바」(T1 캡슐). 홈, 가운데 촬영, 확인 기록 세 칸.
/// Scaffold의 bottomNavigationBar에 넣고 extendBody를 켜서 내용 위에 띄운다.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.current, required this.onTap});

  /// 지금 화면의 탭. 촬영은 선택 상태가 없다.
  final AppTab current;
  final ValueChanged<AppTab> onTap;

  static const barHeight = 68.0;
  static const _sideMargin = 16.0;
  static const _bottomGap = 28.0;

  /// 탭 바가 가리는 높이. 스크롤 내용의 아래 여백에 더한다.
  static double occupiedHeight(BuildContext context) =>
      barHeight + _bottomMargin(context);

  static double _bottomMargin(BuildContext context) =>
      math.max(_bottomGap, MediaQuery.viewPaddingOf(context).bottom + 8);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _sideMargin,
        0,
        _sideMargin,
        _bottomMargin(context),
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _TabItem(
                    label: '홈',
                    asset: 'assets/icons/tab_home.svg',
                    selected: current == AppTab.home,
                    onTap: () => onTap(AppTab.home),
                  ),
                  _TabItem(
                    label: '촬영',
                    asset: 'assets/icons/tab_camera.svg',
                    emphasized: true,
                    onTap: () => onTap(AppTab.capture),
                  ),
                  _TabItem(
                    label: '확인 기록',
                    asset: 'assets/icons/tab_history.svg',
                    selected: current == AppTab.history,
                    onTap: () => onTap(AppTab.history),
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

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.asset,
    required this.onTap,
    this.selected = false,
    this.emphasized = false,
  });

  final String label;
  final String asset;
  final VoidCallback onTap;
  final bool selected;

  /// 가운데 촬영 버튼. 아이콘이 인디고 원 안에 들어간다.
  final bool emphasized;

  static const _width = 108.0;
  static const _height = 56.0;

  @override
  Widget build(BuildContext context) {
    final active = selected || emphasized;
    final color = active ? AppColors.primary : AppColors.textSecondary;
    final radius = BorderRadius.circular(_height / 2);

    return Flexible(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: selected ? AppColors.primaryTint : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              width: _width,
              height: _height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 2,
                children: [
                  if (emphasized)
                    Container(
                      width: 36,
                      height: 36,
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
                    style: TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 14,
                      height: 18 / 14,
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
