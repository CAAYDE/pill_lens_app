// 화면 00-T 약관 전문. 법적 문구가 확정되기 전까지 자리 표시만 둔다.
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_header.dart';

enum TermsTab {
  service('이용약관'),
  privacy('개인정보 처리방침');

  const TermsTab(this.label);

  final String label;
}

class TermsPage extends StatefulWidget {
  const TermsPage({super.key, this.initialTab = TermsTab.service});

  final TermsTab initialTab;

  @override
  State<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends State<TermsPage> {
  static const _articles = {
    '제1조 (목적)': 3,
    '제2조 (정의)': 2,
    '제3조 (서비스의 내용)': 3,
    '제4조 (식별 결과의 한계)': 2,
  };

  late TermsTab _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '약관 및 정책'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s20),
          children: [
            Row(
              spacing: AppSpacing.s8,
              children: [
                for (final tab in TermsTab.values)
                  ChoiceChip(
                    label: Text(tab.label),
                    selected: tab == _tab,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    labelStyle: textTheme.labelMedium?.copyWith(
                      color: tab == _tab
                          ? AppColors.onBrand
                          : AppColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: BoxDecoration(
                color: AppColors.brandSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.s4,
                children: [
                  Text('본문은 확정되면 넣어요', style: textTheme.labelMedium),
                  Text('법적 문구는 나중에 넣어요. 회색 줄은 자리 표시예요.', style: muted),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
            Text('시행일 2026년 [00]월 [00]일', style: muted),
            for (final MapEntry(key: title, value: lines) in _articles.entries)
              _PlaceholderArticle(title: title, lines: lines),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderArticle extends StatelessWidget {
  const _PlaceholderArticle({required this.title, required this.lines});

  final String title;
  final int lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s12,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelMedium),
          for (var line = 0; line < lines; line++)
            FractionallySizedBox(
              widthFactor: line == lines - 1 ? 0.7 : 1,
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.lineDefault,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
