import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Figma TextField 컴포넌트. 라벨은 입력창 위에 따로 둔다.
///
/// 오류는 진한 테두리, 경고 아이콘, 문구를 함께 보여 준다(색만으로 구분하지 않음).
/// [obscure]를 켜면 「보기」 버튼이 붙고, [maxLength]를 주면 「3 / 20」이 붙는다.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscure = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? errorText;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscure;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  static const _height = 56.0;

  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: color, width: width),
  );

  Widget? _suffix(TextTheme textTheme) {
    if (widget.obscure) {
      return TextButton(
        onPressed: () => setState(() => _hidden = !_hidden),
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        child: Text(_hidden ? '보기' : '숨기기'),
      );
    }
    if (widget.maxLength == null) return null;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.s16),
      child: Center(
        widthFactor: 1,
        child: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => Text(
            '${value.text.characters.length} / ${widget.maxLength}',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final error = widget.errorText;
    final hasError = error != null;
    final idleBorder = hasError
        ? _border(AppColors.textPrimary, 2)
        : _border(AppColors.lineInteractive, 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: textTheme.labelMedium),
        const SizedBox(height: AppSpacing.s8),
        SizedBox(
          height: _height,
          child: TextField(
            controller: _controller,
            enabled: widget.enabled,
            obscureText: widget.obscure && _hidden,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            maxLength: widget.maxLength,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: textTheme.bodyMedium,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: textTheme.bodyMedium?.copyWith(
                color: AppColors.textPlaceholder,
              ),
              counterText: '',
              filled: true,
              fillColor: AppColors.bgSurface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s16,
              ),
              suffixIcon: _suffix(textTheme),
              suffixIconConstraints: const BoxConstraints(minHeight: 48),
              enabledBorder: idleBorder,
              disabledBorder: _border(AppColors.lineDefault, 1),
              focusedBorder: hasError
                  ? idleBorder
                  : _border(AppColors.primary, 2),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: AppSpacing.s8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.error_outline,
                  size: 16,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  error,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ] else if (widget.helper != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            widget.helper!,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
