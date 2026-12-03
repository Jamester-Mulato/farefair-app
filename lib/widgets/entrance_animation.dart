import 'package:flutter/material.dart';

/// Choreographed entrance: fades + slides a child in using an [Interval] of a
/// single animation controller, so staggered sequencing needs **no timers**.
///
/// Give each instance a unique [key] (e.g. `ValueKey(item.id)`) so list
/// rebuilds restart the choreography predictably.
class EntranceAnimation extends StatefulWidget {
  final Widget child;

  /// Total choreography duration.
  final Duration duration;

  /// Fraction (0.0 - 0.9) of the timeline to wait before this child animates.
  final double delayFraction;

  /// Optional delay Duration before animation begins.
  final Duration? delay;

  /// Vertical travel distance in logical pixels.
  final double slideDistance;

  const EntranceAnimation({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 640),
    this.delayFraction = 0,
    this.delay,
    this.slideDistance = 18,
  });

  @override
  State<EntranceAnimation> createState() => _EntranceAnimationState();
}

class _EntranceAnimationState extends State<EntranceAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final double fraction = widget.delay != null && widget.duration.inMilliseconds > 0
        ? (widget.delay!.inMilliseconds / widget.duration.inMilliseconds).clamp(0.0, 0.9)
        : widget.delayFraction.clamp(0.0, 0.9);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        fraction,
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final t = _animation.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.slideDistance * (1 - t)),
            child: child,
          ),
        );
      },
      child: RepaintBoundary(child: widget.child),
    );
  }
}
