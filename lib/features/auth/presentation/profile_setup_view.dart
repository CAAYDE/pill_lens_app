import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_text_field.dart';

/// 04 소셜 가입과 04-b 이메일 가입이 같이 쓰는 프로필 설정 화면 본문.
class ProfileSetupView extends StatefulWidget {
  const ProfileSetupView({
    super.key,
    required this.description,
    required this.helper,
    required this.onSubmit,
    this.initialName,
  });

  final String description;
  final String helper;
  final String? initialName;

  /// 실패 처리는 호출한 화면이 맡는다.
  final Future<void> Function(String name) onSubmit;

  @override
  State<ProfileSetupView> createState() => _ProfileSetupViewState();
}

class _ProfileSetupViewState extends State<ProfileSetupView> {
  static const _maxNameLength = 20;
  static const _avatarSize = 104.0;

  late final _nameController = TextEditingController(
    text: widget.initialName?.characters.take(_maxNameLength).string,
  );
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await widget.onSubmit(_nameController.text.trim());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '프로필 설정'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.s12),
                      const _StepBar(filled: 2, total: 3),
                      const SizedBox(height: AppSpacing.s24),
                      Text(
                        '알약렌즈에서 사용할\n프로필을 설정해 주세요',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        widget.description,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      Center(
                        child: Container(
                          width: _avatarSize,
                          height: _avatarSize,
                          decoration: const BoxDecoration(
                            color: AppColors.brandSurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.person_outline,
                            size: 44,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      ValueListenableBuilder(
                        valueListenable: _nameController,
                        builder: (context, _, _) => AppTextField(
                          label: '이름',
                          controller: _nameController,
                          hint: '이름을 입력하세요',
                          helper: widget.helper,
                          maxLength: _maxNameLength,
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.done,
                          enabled: !_saving,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                '다음은 처방 정보를 불러오기 위한\n선택 서비스 연동 단계예요.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              ValueListenableBuilder(
                valueListenable: _nameController,
                builder: (context, value, _) => AppButton(
                  label: '저장하고 서비스 연동하기',
                  loading: _saving,
                  onPressed: value.text.trim().isEmpty ? null : _submit,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepBar extends StatelessWidget {
  const _StepBar({required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.s4,
      children: [
        for (var step = 0; step < total; step++)
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: step < filled
                    ? AppColors.primary
                    : AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
      ],
    );
  }
}
