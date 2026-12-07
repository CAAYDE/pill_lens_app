import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/step_bar.dart';

/// 04 소셜 가입과 04-b 이메일 가입이 같이 쓰는 프로필 설정 화면 본문.
/// 「다음」을 누르면 약관 동의로 넘어가고, 가입 호출은 약관 동의 화면이 한다(로그인 후보 2, 11/24).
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

  /// 앞뒤 공백을 뺀 이름을 받아 다음 화면으로 넘긴다.
  final ValueChanged<String> onSubmit;

  @override
  State<ProfileSetupView> createState() => _ProfileSetupViewState();
}

class _ProfileSetupViewState extends State<ProfileSetupView> {
  static const _maxNameLength = 20;
  static const _avatarSize = 104.0;

  late final _nameController = TextEditingController(
    text: widget.initialName?.characters.take(_maxNameLength).string,
  );
  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() => widget.onSubmit(_nameController.text.trim());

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
                      const StepBar(filled: 2, total: 3),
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
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              ValueListenableBuilder(
                valueListenable: _nameController,
                builder: (context, value, _) => AppButton(
                  label: '다음',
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
