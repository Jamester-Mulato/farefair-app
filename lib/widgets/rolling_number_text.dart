import 'package:flutter/material.dart';

/// A telemetry readout that smoothly *rolls* between changing values
/// (timers, distances, speeds) with a slide-and-fade cross fade, giving the
/// HUD an odometer-like feel.
class RollingNumberText extends StatefulWidget {
  final String value;
  final TextStyle style;

  /// How long each value change takes to settle.
  final Duration duration;

  /// Direction the new digits travel in from (old ones exit the opposite way).
  final Offset slideOffset;

  final Alignment alignment;

  const RollingNumberText({
    super.key,
    required this.value,
    required this.style,
    this.duration = const Duration(milliseconds: 420),
    this.slideOffset = const Offset(0, 0.6),
    this.alignment = Alignment.center,
  });

  @override
  State<RollingNumberText> createState() => _RollingNumberTextState();
}

class _RollingNumberTextState extends State<RollingNumberText> {
  int _changeIndex = 0;

  @override
  void didUpdateWidget(covariant RollingNumberText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _changeIndex++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: widget.duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final bool entering = child.key == ValueKey<int>(_changeIndex);
        final Offset from = entering ? widget.slideOffset : -widget.slideOffset;
        final Animatable<Offset> slide =
            Tween<Offset>(begin: from, end: Offset.zero);
        return ClipRect(
          child: FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: animation.drive(slide),
              child: child,
            ),
          ),
        );
      },
      child: Text(
        widget.value,
        key: ValueKey<int>(_changeIndex),
        style: widget.style.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
