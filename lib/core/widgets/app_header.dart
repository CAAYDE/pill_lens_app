import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Figma AppHeader 뒤로 가기 변형. 뒤로 갈 곳이 없으면 버튼이 나오지 않는다.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({super.key, required this.title, this.bordered = false});

  final String title;

  /// 아래쪽 구분선. 본문 바탕이 회색인 화면(3 마이페이지 계열)에서 켠다.
  final bool bordered;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    return AppBar(
      backgroundColor: AppColors.bgSurface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: bordered
          ? const Border(bottom: BorderSide(color: AppColors.lineDefault))
          : null,
      centerTitle: false,
      // 뒤로 가기가 없으면 제목을 본문 여백에 맞춘다.
      titleSpacing: canPop ? 0 : AppSpacing.s20,
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: false,
      leading: canPop
          ? IconButton(
              icon: const Icon(Icons.chevron_left, size: 28),
              tooltip: '뒤로 가기',
              onPressed: () => Navigator.maybePop(context),
            )
          : null,
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
