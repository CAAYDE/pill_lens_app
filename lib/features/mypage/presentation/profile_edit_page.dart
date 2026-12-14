// 화면 3-1 프로필 수정, 3-1-b 이름 비었을 때
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_toast.dart';
import '../../auth/presentation/session_controller.dart';
import 'my_page.dart';

class ProfileEditPage extends ConsumerStatefulWidget {
  const ProfileEditPage({super.key});

  @override
  ConsumerState<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends ConsumerState<ProfileEditPage> {
  static const _maxNameLength = 20;

  late final String _savedName = ref.read(meProvider).value?.name ?? '';
  late final _name = TextEditingController(text: _savedName);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).updateName(_name.text.trim());
      ref.invalidate(meProvider);
      if (!mounted) return;
      showAppToast(context, '이름을 바꿨어요');
      context.pop();
    } on ApiException catch (exception) {
      if (!mounted) return;
      showAppToast(context, exception.message);
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);
    final me = ref.watch(meProvider).value;
    final hasEmailLogin = me?.hasEmailLogin ?? false;

    return Scaffold(
      backgroundColor: AppColors.bgSurface,
      appBar: const AppHeader(title: '프로필 수정', bordered: true),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.s24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('프로필과 계정을 관리해요', style: textTheme.titleLarge),
                      const SizedBox(height: 6),
                      Text(
                        hasEmailLogin
                            ? '이름을 바꾸고 비밀번호를 수정할 수 있어요.'
                            : '이름을 바꿀 수 있어요.',
                        style: muted,
                      ),
                      const SizedBox(height: AppSpacing.s20),
                      const Center(child: ProfileAvatar(size: 104)),
                      const SizedBox(height: AppSpacing.s20),
                      ValueListenableBuilder(
                        valueListenable: _name,
                        builder: (context, value, _) => AppTextField(
                          label: '이름',
                          controller: _name,
                          hint: '이름을 입력해 주세요',
                          errorText: value.text.trim().isEmpty
                              ? '이름을 1자 이상 입력해 주세요.'
                              : null,
                          maxLength: _maxNameLength,
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.done,
                          enabled: !_saving,
                        ),
                      ),
                      if (me != null && me.loginMethods.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s16),
                        Text('계정 정보', style: textTheme.labelMedium),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          decoration: BoxDecoration(
                            color: AppColors.brandSurface,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: AppSpacing.s12,
                            children: [
                              Text('로그인 수단', style: muted),
                              Text(
                                me.loginMethods
                                    .map((method) => method.label)
                                    .join(', '),
                                style: textTheme.bodyMedium,
                              ),
                              // 비밀번호는 이메일로 가입한 계정에만 있다.
                              if (hasEmailLogin)
                                OutlinedButton(
                                  clipBehavior: Clip.none,
                                  onPressed: _saving
                                      ? null
                                      : () => context.pushNamed(
                                          Routes.passwordChange,
                                        ),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.bgSurface,
                                    minimumSize: const Size.fromHeight(48),
                                  ),
                                  child: const Text('비밀번호 수정'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Text(
                '이름 변경사항을 저장하면 마이페이지로 돌아가요.',
                textAlign: TextAlign.center,
                style: muted,
              ),
              const SizedBox(height: AppSpacing.s12),
              ValueListenableBuilder(
                valueListenable: _name,
                builder: (context, value, _) {
                  final name = value.text.trim();
                  return AppButton(
                    label: '저장하기',
                    loading: _saving,
                    onPressed: name.isEmpty || name == _savedName
                        ? null
                        : _save,
                  );
                },
              ),
              const SizedBox(height: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}
