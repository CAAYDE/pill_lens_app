// 보안 숫자 키패드(Figma 컴포넌트 「보안 키패드」, 「보안 키패드/키」, 06-A 주민등록번호에서 씀).
// 시스템 키보드 대신 화면 아래에 붙는 앱 키패드. 누른 값은 콜백으로만 넘기고 여기서는 들고 있지 않는다.
// 누른 숫자를 로그나 디버그 출력에 남기지 않는다.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_colors.dart';

/// 숫자 키패드. 4줄 3칸이고 맨 아래 줄 왼쪽은 전체 지우기, 오른쪽은 지우기로 고정.
///
/// - [shuffle]: 켜면 0~9 자리를 섞는다. 섞기는 위젯이 처음 만들어질 때 한 번만 하고
///   누를 때마다 섞지 않는다. 다시 섞으려면 부모가 새 [Key]를 줘서 새로 만든다.
///   끄면 전화 키패드 순서(1 2 3 / 4 5 6 / 7 8 9 / 0).
/// - [decoyPress]: 켜면 숫자 키를 누를 때 다른 숫자 키 하나도 같이 눌린 모습(배경색만)을
///   보인다. 가짜 키는 누를 때마다 새로 고르고 입력값에는 영향이 없다.
/// - [random]: 섞기와 가짜 키 고르기에 쓴다. 기본은 [Random.secure]. 테스트에서만 넣는다.
class NumberKeypad extends StatefulWidget {
  const NumberKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
    required this.onClose,
    this.title = '보안 키패드',
    this.shuffle = false,
    this.decoyPress = false,
    this.random,
  });

  final ValueChanged<int> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onClose;
  final String title;
  final bool shuffle;
  final bool decoyPress;
  final Random? random;

  /// 키 높이(Figma 56).
  static const keyHeight = 56.0;

  /// 숫자 키를 테스트에서 찾을 때 쓰는 키. 배경색이 있는 상자에 붙는다.
  static Key digitKey(int digit) => ValueKey('number-keypad-digit-$digit');
  static const backspaceKey = ValueKey('number-keypad-backspace');
  static const clearKey = ValueKey('number-keypad-clear');

  /// 전화 키패드 순서. 마지막 0은 맨 아래 줄 가운데.
  static const phoneOrder = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];

  @override
  State<NumberKeypad> createState() => _NumberKeypadState();
}

class _NumberKeypadState extends State<NumberKeypad> {
  late final Random _random = widget.random ?? Random.secure();

  /// 숫자 칸 10개에 들어갈 숫자. 앞 9개는 위 세 줄, 마지막은 맨 아래 줄 가운데.
  late final List<int> _digits;

  /// 지금 손가락이 닿아 있는 숫자 칸과 같이 눌린 모습을 보일 가짜 칸(칸 번호).
  int? _pressedSlot;
  int? _decoySlot;

  @override
  void initState() {
    super.initState();
    _digits = [...NumberKeypad.phoneOrder];
    if (widget.shuffle) _digits.shuffle(_random);
  }

  void _pressDown(int slot) {
    int? decoy;
    if (widget.decoyPress) {
      // 누른 칸을 뺀 9칸 중 하나를 고른다.
      final pick = _random.nextInt(_digits.length - 1);
      decoy = pick >= slot ? pick + 1 : pick;
    }
    setState(() {
      _pressedSlot = slot;
      _decoySlot = decoy;
    });
  }

  void _release() {
    if (_pressedSlot == null && _decoySlot == null) return;
    setState(() {
      _pressedSlot = null;
      _decoySlot = null;
    });
  }

  void _tapDigit(int slot) {
    HapticFeedback.lightImpact();
    widget.onDigit(_digits[slot]);
  }

  Widget _digitKey(int slot, TextStyle? style) {
    final digit = _digits[slot];
    return _KeypadKey(
      boxKey: NumberKeypad.digitKey(digit),
      semanticsLabel: '$digit',
      pressed: slot == _pressedSlot || slot == _decoySlot,
      onTapDown: () => _pressDown(slot),
      onTapEnd: _release,
      onTap: () => _tapDigit(slot),
      child: Text('$digit', style: style),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final digitStyle = textTheme.headlineSmall?.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w600,
      color: AppColors.textPrimary,
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget row(List<Widget> keys) => Row(
      spacing: AppSpacing.s8,
      children: [for (final key in keys) Expanded(child: key)],
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.brandSurface,
        border: Border(top: BorderSide(color: AppColors.lineDefault)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Row(
                children: [
                  SvgPicture.asset(
                    'assets/icons/lock_16.svg',
                    width: 16,
                    height: 16,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onClose,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('닫기'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s16,
              0,
              AppSpacing.s16,
              AppSpacing.s8,
            ),
            child: Column(
              spacing: AppSpacing.s8,
              children: [
                for (var line = 0; line < 3; line++)
                  row([
                    for (var i = 0; i < 3; i++)
                      _digitKey(line * 3 + i, digitStyle),
                  ]),
                row([
                  _KeypadKey(
                    boxKey: NumberKeypad.clearKey,
                    semanticsLabel: '전체 지우기',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onClear();
                    },
                    child: Text(
                      '전체 지우기',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  _digitKey(9, digitStyle),
                  _KeypadKey(
                    boxKey: NumberKeypad.backspaceKey,
                    semanticsLabel: '지우기',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onBackspace();
                    },
                    child: SvgPicture.asset(
                      'assets/icons/backspace_28.svg',
                      width: 28,
                      height: 28,
                      excludeFromSemantics: true,
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 키 하나. 누르는 동안 배경색만 brand/tint로 바뀌고 테두리는 그대로.
/// 지우기 키처럼 [pressed]를 부모가 주지 않으면 스스로 눌림을 그린다.
class _KeypadKey extends StatefulWidget {
  const _KeypadKey({
    required this.boxKey,
    required this.semanticsLabel,
    required this.onTap,
    required this.child,
    this.pressed,
    this.onTapDown,
    this.onTapEnd,
  });

  final Key boxKey;
  final String semanticsLabel;
  final VoidCallback onTap;
  final Widget child;
  final bool? pressed;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapEnd;

  @override
  State<_KeypadKey> createState() => _KeypadKeyState();
}

class _KeypadKeyState extends State<_KeypadKey> {
  bool _down = false;

  void _setDown(bool down) {
    if (widget.pressed == null && _down != down) setState(() => _down = down);
    if (down) {
      widget.onTapDown?.call();
    } else {
      widget.onTapEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pressed = widget.pressed ?? _down;
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _setDown(true),
        onTapUp: (_) => _setDown(false),
        onTapCancel: () => _setDown(false),
        onTap: widget.onTap,
        child: DecoratedBox(
          key: widget.boxKey,
          decoration: BoxDecoration(
            color: pressed ? AppColors.primaryTint : AppColors.bgSurface,
            border: Border.all(color: AppColors.lineDefault),
            borderRadius: BorderRadius.circular(10),
          ),
          child: SizedBox(
            height: NumberKeypad.keyHeight,
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}
