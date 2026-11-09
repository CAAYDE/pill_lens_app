import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Figma AppHeader 뒤로 가기 변형. 뒤로 갈 곳이 없으면 버튼이 나오지 않는다.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({super.key, required this.title});

  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.bgSurface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: false,
      leading: Navigator.canPop(context)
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
