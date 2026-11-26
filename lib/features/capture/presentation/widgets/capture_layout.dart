import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_header.dart';

/// 촬영 뒤 화면(1-1-1 계열, 1-1-2 계열)의 공통 틀. 회색 바탕, 아래에 흰 버튼 영역.
class CaptureLayout extends StatelessWidget {
  const CaptureLayout({
    super.key,
    required this.headerTitle,
    required this.children,
    this.title,
    this.description,
    this.bottom = const [],
    this.background = AppColors.bgPage,
  });

  final String headerTitle;

  /// 큰 제목. 숫자에 색을 넣으려면 [highlightTitle]을 쓴다.
  final Widget? title;
  final String? description;
  final List<Widget> children;
  final List<Widget> bottom;
  final Color background;

  /// 「알약 **4개**를 찾았어요」처럼 가운데만 인디고로.
  static Widget highlightTitle(
    BuildContext context,
    String before,
    String highlight,
    String after,
  ) {
    final style = Theme.of(context).textTheme.headlineSmall;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: before),
          TextSpan(
            text: highlight,
            style: const TextStyle(color: AppColors.primary),
          ),
          TextSpan(text: after),
        ],
      ),
    );
  }

  static Widget plainTitle(BuildContext context, String text) =>
      Text(text, style: Theme.of(context).textTheme.headlineSmall);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: background,
      appBar: AppHeader(title: headerTitle, bordered: true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s20,
                AppSpacing.s20,
                AppSpacing.s20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?title,
                  if (description != null) ...[
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      description!,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (title != null || description != null)
                    const SizedBox(height: AppSpacing.s20),
                  ...children,
                ],
              ),
            ),
          ),
          if (bottom.isNotEmpty)
            DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.bgSurface,
                border: Border(top: BorderSide(color: AppColors.lineDefault)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s12,
                    AppSpacing.s20,
                    AppSpacing.s12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.s8,
                    children: bottom,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 회색 글씨 안내 한 줄(버튼 위아래).
class CaptureNote extends StatelessWidget {
  const CaptureNote(this.text, {super.key, this.center = true});

  final String text;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: AppColors.textSecondary),
    );
  }
}
