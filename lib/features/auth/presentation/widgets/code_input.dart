import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';

/// 인증번호 입력칸. 보이지 않는 입력창 하나를 칸 여러 개로 나눠 보여 준다.
class CodeInput extends StatefulWidget {
  const CodeInput({
    super.key,
    required this.controller,
    required this.enabled,
    required this.hasError,
    this.length = 6,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool hasError;
  final int length;
  final ValueChanged<String>? onChanged;

  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  static const _height = 58.0;

  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() => setState(() {});

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Border _borderFor(int index, int filled) {
    if (widget.hasError) {
      return Border.all(color: AppColors.textPrimary, width: 2);
    }
    if (!widget.enabled) {
      return Border.all(color: AppColors.lineDefault);
    }
    final isCurrent = _focusNode.hasFocus && index == filled;
    return isCurrent
        ? Border.all(color: AppColors.primary, width: 2)
        : Border.all(color: AppColors.lineInteractive);
  }

  @override
  Widget build(BuildContext context) {
    final digitStyle = Theme.of(context).textTheme.titleLarge;
    return SizedBox(
      height: _height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: ValueListenableBuilder(
              valueListenable: widget.controller,
              builder: (context, value, _) => Row(
                spacing: AppSpacing.s8,
                children: [
                  for (var index = 0; index < widget.length; index++)
                    Expanded(
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.bgSurface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: _borderFor(index, value.text.length),
                        ),
                        child: Text(
                          index < value.text.length ? value.text[index] : '',
                          style: digitStyle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              enabled: widget.enabled,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              onChanged: widget.onChanged,
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
