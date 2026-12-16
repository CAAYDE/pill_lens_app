import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/storage/app_prefs.dart';

class LoginMethodRow extends StatelessWidget {
  const LoginMethodRow({super.key, required this.method, this.style});

  final LoginMethod method;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final (label, background, icon) = switch (method) {
      LoginMethod.kakao => (
        '카카오',
        const Color(0xFFFEE500),
        SvgPicture.asset(
          'assets/icons/kakao_symbol.svg',
          width: 15,
          height: 15,
        ),
      ),
      LoginMethod.naver => (
        '네이버',
        const Color(0xFF03C75A),
        const Text(
          'N',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w900,
            height: 1,
          ),
        ),
      ),
      LoginMethod.email => (
        '이메일',
        AppColors.primary,
        const Icon(Icons.mail_outline_rounded, size: 16, color: Colors.white),
      ),
    };
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(7),
            ),
            child: icon,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(label, style: style)),
      ],
    );
  }
}
