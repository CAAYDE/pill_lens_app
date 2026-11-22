import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// 웹(크롬)에서 개발할 때 화면을 아이폰 크기 틀 안에 넣는다. 앱 화면은 그대로이고 크기만 제한한다.
///
/// 창이 폰 폭(430px)보다 좁으면 틀 없이 꽉 채운다(폰 브라우저). 창 높이가 모자라면 틀의 높이만 줄인다.
/// 팝업과 토스트도 틀 안에서 뜬다(Navigator 안쪽에 있어서).
class WebPhoneFrame extends StatelessWidget {
  const WebPhoneFrame({super.key, required this.child});

  /// iPhone 14, 15 기준 논리 크기.
  static const phoneSize = Size(390, 844);
  static const _margin = 16.0;
  static const _maxFramelessWidth = 430.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= _maxFramelessWidth) return child;

        final height = (constraints.maxHeight - _margin * 2).clamp(
          0.0,
          phoneSize.height,
        );
        final size = Size(phoneSize.width, height);
        final media = MediaQuery.of(context);

        return ColoredBox(
          color: const Color(0xFFE6E8EC),
          child: Center(
            child: Container(
              width: size.width,
              height: size.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: AppColors.textPrimary, width: 6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 32,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                // 앱은 이 틀을 화면 전체로 알고 그린다.
                child: MediaQuery(
                  data: media.copyWith(size: size, padding: EdgeInsets.zero),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
