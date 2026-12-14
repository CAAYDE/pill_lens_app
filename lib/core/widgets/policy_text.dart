// 약관, 개인정보 처리방침, 동의 전문처럼 조항을 차례로 보여 주는 글.
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// 조항 하나. [paragraphs]는 문단마다 한 줄씩 보인다.
class PolicyArticle {
  const PolicyArticle(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

class PolicyArticleList extends StatelessWidget {
  const PolicyArticleList({super.key, required this.articles});

  final List<PolicyArticle> articles;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium?.copyWith(
      color: AppColors.textSecondary,
      height: 1.6,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s24,
      children: [
        for (final article in articles)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.s8,
            children: [
              Semantics(
                header: true,
                child: Text(article.title, style: textTheme.labelLarge),
              ),
              for (final paragraph in article.paragraphs)
                Text(paragraph, style: body),
            ],
          ),
      ],
    );
  }
}
