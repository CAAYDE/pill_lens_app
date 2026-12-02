// 06-A 주민등록번호 입력. 은행 앱처럼 앞 6자리와 뒤 7자리를 두 칸으로 나누고 뒷자리만 가린다.
// 두 칸 모두 시스템 키보드를 띄우지 않고 앱 보안 키패드(lib/core/widgets/number_keypad.dart)로 받는다.
// 값은 저장하지 않는다(화면이 컨트롤러에 들고 있다가 요청에만 쓴다). 로그, print, 디버그 출력에 남기지 않는다.
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_error_text.dart';
import '../../../../core/widgets/number_keypad.dart';

enum IdentityPart { front, back }

/// 주민등록번호 두 칸과 보안 키패드를 잇는다.
/// 값은 화면이 가진 [front], [back] 컨트롤러에 그대로 넣어서 제출과 검사 코드는 바뀌지 않는다.
class IdentityKeypadController extends ChangeNotifier {
  IdentityKeypadController({
    required this.front,
    required this.back,
    this.random,
  });

  final TextEditingController front;
  final TextEditingController back;

  /// 테스트에서만 넣는다. 기본은 키패드가 [Random.secure]를 쓴다.
  final Random? random;

  IdentityPart? _active;
  int _session = 0;

  /// 키패드가 붙어 있는 칸. null이면 키패드가 닫혀 있다.
  IdentityPart? get active => _active;
  bool get isOpen => _active != null;

  /// 키패드를 새로 열 때마다 1씩 는다. 뒷자리 키패드는 이 값이 바뀔 때만 다시 섞는다.
  int get session => _session;

  void open(IdentityPart part) {
    if (_active == part) return;
    _active = part;
    _session++;
    notifyListeners();
  }

  void close() {
    if (_active == null) return;
    _active = null;
    notifyListeners();
  }

  TextEditingController? get _activeController => switch (_active) {
    IdentityPart.front => front,
    IdentityPart.back => back,
    null => null,
  };

  void input(int digit) {
    final controller = _activeController;
    if (controller == null) return;
    final max = _active == IdentityPart.front
        ? IdentityNumberField.frontLength
        : IdentityNumberField.backLength;
    // 자리가 다 찼으면 더 받지 않는다.
    if (controller.text.length >= max) return;
    controller.text += '$digit';
    if (controller.text.length < max) return;
    // 앞 6자리를 채우면 뒷칸으로, 뒤 7자리를 채우면 키패드를 닫는다.
    if (_active == IdentityPart.front) {
      open(IdentityPart.back);
    } else {
      close();
    }
  }

  void backspace() {
    final controller = _activeController;
    if (controller == null) return;
    // 뒷칸이 빈 채로 지우면 앞칸 끝으로 돌아간다(앞칸 글자는 지우지 않는다).
    if (_active == IdentityPart.back && controller.text.isEmpty) {
      open(IdentityPart.front);
      return;
    }
    if (controller.text.isEmpty) return;
    controller.text = controller.text.substring(0, controller.text.length - 1);
  }

  void clear() => _activeController?.clear();
}

/// 06-A에서 화면 아래에 붙이는 보안 키패드. 앞자리는 전화 키패드 순서 그대로,
/// 뒷자리는 열 때마다 섞고 누를 때 가짜 키 하나도 같이 눌린 모습을 보인다.
class IdentityKeypad extends StatelessWidget {
  const IdentityKeypad({super.key, required this.controller});

  final IdentityKeypadController controller;

  @override
  Widget build(BuildContext context) {
    final back = controller.active == IdentityPart.back;
    return TapRegion(
      groupId: IdentityNumberField.tapRegionGroup,
      child: NumberKeypad(
        // 새로 열 때마다 새 위젯으로 만들어 뒷자리를 다시 섞는다.
        key: ValueKey(controller.session),
        shuffle: back,
        decoyPress: back,
        random: controller.random,
        onDigit: controller.input,
        onBackspace: controller.backspace,
        onClear: controller.clear,
        onClose: controller.close,
      ),
    );
  }
}

class IdentityNumberField extends StatefulWidget {
  const IdentityNumberField({
    super.key,
    required this.controller,
    this.errorText,
    this.enabled = true,
  });

  static const frontLength = 6;
  static const backLength = 7;

  // 테스트에서 칸과 커서를 찾을 때 쓴다.
  static const frontKey = ValueKey('identity-front');
  static const backKey = ValueKey('identity-back');
  static const cursorKey = ValueKey('identity-cursor');

  /// 칸과 키패드를 같은 묶음으로 둬서, 이 둘 바깥을 누를 때만 키패드를 닫는다.
  static const tapRegionGroup = IdentityNumberField;

  final IdentityKeypadController controller;
  final String? errorText;
  final bool enabled;

  @override
  State<IdentityNumberField> createState() => _IdentityNumberFieldState();
}

class _IdentityNumberFieldState extends State<IdentityNumberField> {
  static const _height = 56.0;

  bool _hidden = true;
  bool _wasOpen = false;

  IdentityKeypadController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _controller.front.addListener(_onChanged);
    _controller.back.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(IdentityNumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      for (final listenable in [
        oldWidget.controller,
        oldWidget.controller.front,
        oldWidget.controller.back,
      ]) {
        listenable.removeListener(_onChanged);
      }
      _controller.addListener(_onChanged);
      _controller.front.addListener(_onChanged);
      _controller.back.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.front.removeListener(_onChanged);
    _controller.back.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final open = _controller.isOpen;
    if (open && !_wasOpen) {
      // 다른 칸의 시스템 키보드를 내리고, 키패드가 붙은 뒤 이 칸이 키패드 위로 보이게 스크롤한다.
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 200),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    }
    _wasOpen = open;
    setState(() {});
  }

  void _activate(IdentityPart part) {
    if (!widget.enabled) return;
    _controller.open(part);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final error = widget.errorText;
    final active = _controller.active;
    final backLength = _controller.back.text.length;

    return PopScope(
      // 키패드가 떠 있으면 뒤로 가기는 화면을 나가지 않고 키패드만 닫는다.
      canPop: !_controller.isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _controller.close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('주민등록번호', style: textTheme.labelMedium),
          const SizedBox(height: AppSpacing.s8),
          TapRegion(
            groupId: IdentityNumberField.tapRegionGroup,
            onTapOutside: (_) => _controller.close(),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _DigitBox(
                    key: IdentityNumberField.frontKey,
                    height: _height,
                    text: _controller.front.text,
                    hint: '앞 6자리',
                    semanticsLabel: '주민등록번호 앞 6자리',
                    semanticsValue: _controller.front.text,
                    focused: active == IdentityPart.front,
                    hasError: error != null,
                    enabled: widget.enabled,
                    onTap: () => _activate(IdentityPart.front),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                  ),
                  child: Text('-', style: textTheme.bodyMedium),
                ),
                Expanded(
                  flex: 7,
                  child: _DigitBox(
                    key: IdentityNumberField.backKey,
                    height: _height,
                    text: _hidden ? '•' * backLength : _controller.back.text,
                    hint: '뒤 7자리',
                    semanticsLabel: '주민등록번호 뒤 7자리',
                    // 값은 읽지 않고 몇 자리 넣었는지만 읽는다.
                    semanticsValue:
                        '뒤 ${IdentityNumberField.backLength}자리 중 $backLength자리 입력됨',
                    obscured: _hidden,
                    focused: active == IdentityPart.back,
                    hasError: error != null,
                    enabled: widget.enabled,
                    onTap: () => _activate(IdentityPart.back),
                    trailing: TextButton(
                      onPressed: widget.enabled
                          ? () => setState(() => _hidden = !_hidden)
                          : null,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(_hidden ? '보기' : '숨기기'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.s8),
            AppErrorText(error),
          ],
        ],
      ),
    );
  }
}

/// 키패드로만 채우는 칸. 텍스트 필드가 아니라서 시스템 키보드, 복사, 붙여넣기, 선택이 없다.
/// 테두리는 앱 입력칸(AppTextField)과 같은 규칙: 기본 1px, 입력 중 인디고 2px, 오류면 검은 2px.
class _DigitBox extends StatelessWidget {
  const _DigitBox({
    super.key,
    required this.height,
    required this.text,
    required this.hint,
    required this.semanticsLabel,
    required this.semanticsValue,
    required this.focused,
    required this.hasError,
    required this.enabled,
    required this.onTap,
    this.obscured = false,
    this.trailing,
  });

  final double height;
  final String text;
  final String hint;
  final String semanticsLabel;
  final String semanticsValue;
  final bool focused;
  final bool hasError;
  final bool enabled;
  final bool obscured;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final BorderSide side;
    if (!enabled) {
      side = const BorderSide(color: AppColors.lineDefault);
    } else if (hasError) {
      side = const BorderSide(color: AppColors.textPrimary, width: 2);
    } else if (focused) {
      side = const BorderSide(color: AppColors.primary, width: 2);
    } else {
      side = const BorderSide(color: AppColors.lineInteractive);
    }
    final empty = text.isEmpty;
    final cursor = Container(
      key: IdentityNumberField.cursorKey,
      width: 2,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(1),
      ),
    );

    return Semantics(
      textField: true,
      focused: focused,
      enabled: enabled,
      label: semanticsLabel,
      value: semanticsValue,
      onTap: enabled ? onTap : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.only(left: AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppColors.bgSurface,
            border: Border.fromBorderSide(side),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (focused && empty) cursor,
                    Flexible(
                      child: ExcludeSemantics(
                        child: Text(
                          empty ? hint : text,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: textTheme.bodyMedium?.copyWith(
                            color: empty ? AppColors.textPlaceholder : null,
                            letterSpacing: obscured && !empty ? 2 : null,
                          ),
                        ),
                      ),
                    ),
                    if (focused && !empty) cursor,
                  ],
                ),
              ),
              ?trailing,
              if (trailing == null) const SizedBox(width: AppSpacing.s16),
            ],
          ),
        ),
      ),
    );
  }
}
