import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';

class DosingStep extends StatelessWidget {
  const DosingStep({
    super.key,
    required this.preview,
    required this.message,
    required this.controller,
    required this.onChanged,
    required this.busy,
    required this.error,
    required this.footerLabel,
    required this.onSave,
    required this.onSkip,
  });

  final Widget preview;
  final String? message;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool busy;
  final String? error;
  final String footerLabel;
  final VoidCallback onSave;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final theme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, bounds) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (!keyboard)
                Text(
                  message ?? '사진에서 투약 정보를 누르거나 직접 입력해 주세요.',
                  style: theme.bodySmall,
                ),
              SizedBox(
                height: (bounds.maxHeight * (keyboard ? .23 : .4)).clamp(
                  96.0,
                  360.0,
                ),
                child: preview,
              ),
              TextField(
                controller: controller,
                enabled: !busy,
                maxLines: 2,
                minLines: 1,
                onChanged: (_) => onChanged(),
                decoration: InputDecoration(
                  hintText: '예: 1정 3회 5일',
                  hintStyle: const TextStyle(color: AppColors.textSecondary),
                  errorText: error,
                  errorMaxLines: 5,
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (!keyboard)
                TextButton(
                  onPressed: busy ? null : onSkip,
                  child: const Text('투약 정보 건너뛰기'),
                ),
              AppButton(label: footerLabel, onPressed: busy ? null : onSave),
            ],
          ),
        );
      },
    );
  }
}
