import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// 선택 표시의 양 끝이 이동한 비율(0~1)을 각각 전달한다.
class SpringTabBuilder extends StatefulWidget {
  const SpringTabBuilder({
    super.key,
    required this.position,
    this.initialPosition,
    required this.builder,
  });
  final double position;
  final double? initialPosition;
  final Widget Function(double left, double right) builder;

  @override
  State<SpringTabBuilder> createState() => _SpringTabBuilderState();
}

class _SpringTabBuilderState extends State<SpringTabBuilder>
    with TickerProviderStateMixin {
  late final _leftEdge = AnimationController.unbounded(
    vsync: this,
    value: widget.initialPosition ?? widget.position,
  );
  late final _rightEdge = AnimationController.unbounded(
    vsync: this,
    value: widget.initialPosition ?? widget.position,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialPosition != null ||
        MediaQuery.disableAnimationsOf(context)) {
      _movePill();
    }
  }

  @override
  void didUpdateWidget(SpringTabBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position) _movePill();
  }

  void _movePill() {
    final target = widget.position;
    if (MediaQuery.disableAnimationsOf(context)) {
      _leftEdge.value = target;
      _rightEdge.value = target;
      return;
    }

    // Tab Pill by DesignBookmark: the leading edge pulls the trailing edge.
    const leading = SpringDescription(mass: 1, stiffness: 620, damping: 40);
    const trailing = SpringDescription(mass: 1, stiffness: 170, damping: 19);
    final movingRight = target > (_leftEdge.value + _rightEdge.value) / 2;

    void move(AnimationController edge, SpringDescription spring) {
      if (edge.value == target && !edge.isAnimating) return;
      edge.animateWith(
        SpringSimulation(spring, edge.value, target, edge.velocity),
      );
    }

    move(_leftEdge, movingRight ? trailing : leading);
    move(_rightEdge, movingRight ? leading : trailing);
  }

  @override
  void dispose() {
    _leftEdge.dispose();
    _rightEdge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_leftEdge, _rightEdge]),
    builder: (context, _) => widget.builder(
      _leftEdge.value.clamp(0.0, 1.0),
      _rightEdge.value.clamp(0.0, 1.0),
    ),
  );
}
