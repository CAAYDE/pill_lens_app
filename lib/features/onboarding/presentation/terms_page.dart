// 화면 00-T 약관 전문. 본문은 terms_text.dart(12/14 초안, 법률 검토 전).
import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/policy_text.dart';
import 'terms_text.dart';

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
              child: Text(
                '연구용 프로토타입의 $termsDraftLabel이에요. 운영하면서 바뀔 수 있어요.',
                style: muted,
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
            PolicyArticleList(
              articles: _tab == TermsTab.service ? serviceTerms : privacyPolicy,
            ),
          ],
        ),
      ),
    );
  }
}
