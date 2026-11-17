// 06-A 주민등록번호 입력. 은행 앱처럼 앞 6자리와 뒤 7자리를 두 칸으로 나누고 뒷자리만 가린다.
// 앞자리 6개를 채우면 뒷자리 칸으로 넘어간다. 값은 저장하지 않는다(화면이 들고 있다가 요청에만 쓴다).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_error_text.dart';

class IdentityNumberField extends StatefulWidget {
  const IdentityNumberField({
    super.key,
    required this.front,
    required this.back,
    this.errorText,
    this.enabled = true,
  });

  static const frontLength = 6;
  static const backLength = 7;

  final TextEditingController front;
  final TextEditingController back;
  final String? errorText;
  final bool enabled;

  @override
  State<IdentityNumberField> createState() => _IdentityNumberFieldState();
}

class _IdentityNumberFieldState extends State<IdentityNumberField> {
  static const _height = 56.0;

  final _backFocus = FocusNode();
  bool _hidden = true;

  @override
  void dispose() {
    _backFocus.dispose();
    super.dispose();
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: color, width: width),
  );

  InputDecoration _decoration(
    TextTheme textTheme, {
    required String hint,
    Widget? suffix,
  }) {
    final hasError = widget.errorText != null;
    final idle = hasError
        ? _border(AppColors.textPrimary, 2)
        : _border(AppColors.lineInteractive, 1);
    return InputDecoration(
      hintText: hint,
      hintStyle: textTheme.bodyMedium?.copyWith(
        color: AppColors.textPlaceholder,
      ),
      counterText: '',
      filled: true,
      fillColor: AppColors.bgSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
      suffixIcon: suffix,
      suffixIconConstraints: const BoxConstraints(minHeight: 48),
      enabledBorder: idle,
      disabledBorder: _border(AppColors.lineDefault, 1),
      focusedBorder: hasError ? idle : _border(AppColors.primary, 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final error = widget.errorText;
    final digits = FilteringTextInputFormatter.digitsOnly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('주민등록번호', style: textTheme.labelMedium),
        const SizedBox(height: AppSpacing.s8),
        Row(
          children: [
            Expanded(
              flex: 5,
              child: SizedBox(
                height: _height,
                child: Semantics(
                  label: '주민등록번호 앞 6자리',
                  child: TextField(
                    controller: widget.front,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    maxLength: IdentityNumberField.frontLength,
                    inputFormatters: [digits],
                    style: textTheme.bodyMedium,
                    decoration: _decoration(textTheme, hint: '앞 6자리'),
                    onChanged: (value) {
                      if (value.length == IdentityNumberField.frontLength) {
                        _backFocus.requestFocus();
                      }
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8),
              child: Text('-', style: textTheme.bodyMedium),
            ),
            Expanded(
              flex: 7,
              child: SizedBox(
                height: _height,
                child: Semantics(
                  label: '주민등록번호 뒤 7자리',
                  child: TextField(
                    controller: widget.back,
                    focusNode: _backFocus,
                    enabled: widget.enabled,
                    obscureText: _hidden,
                    enableSuggestions: false,
                    autocorrect: false,
                    enableIMEPersonalizedLearning: false,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    maxLength: IdentityNumberField.backLength,
                    inputFormatters: [digits],
                    style: textTheme.bodyMedium,
                    decoration: _decoration(
                      textTheme,
                      hint: '뒤 7자리',
                      suffix: TextButton(
                        onPressed: () => setState(() => _hidden = !_hidden),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        child: Text(_hidden ? '보기' : '숨기기'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.s8),
          AppErrorText(error),
        ],
      ],
    );
  }
}
