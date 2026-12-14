import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_bottom_nav.dart';
import 'router.dart';

/// 하단 탭 바를 누르면 부른다. 홈과 확인 기록은 탭이라 쌓지 않고 바꿔 끼운다.
void openAppTab(BuildContext context, AppTab tab, {required AppTab current}) {
  if (tab == current) return;
  switch (tab) {
    case AppTab.home:
      context.goNamed(Routes.home, extra: current.name);
    case AppTab.history:
      context.goNamed(Routes.records, extra: current.name);
    case AppTab.capture:
      // 촬영은 탭이 아니라 위에 쌓는 화면이다. 닫으면 보던 탭으로 돌아온다.
      context.pushNamed(Routes.capture);
  }
}

AppTab? previousAppTab(Object? extra) => switch (extra) {
  'home' => AppTab.home,
  'history' => AppTab.history,
  _ => null,
};
