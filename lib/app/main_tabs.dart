import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_bottom_nav.dart';
import '../core/widgets/app_toast.dart';
import 'router.dart';

/// 하단 탭 바를 누르면 부른다. 홈과 확인 기록은 탭이라 쌓지 않고 바꿔 끼운다.
void openAppTab(BuildContext context, AppTab tab, {required AppTab current}) {
  if (tab == current) return;
  switch (tab) {
    case AppTab.home:
      context.goNamed(Routes.home);
    case AppTab.history:
      context.goNamed(Routes.records);
    case AppTab.capture:
      // TODO(1-1): 촬영 화면이 생기면 연결한다.
      showAppToast(context, '준비 중이에요');
  }
}
