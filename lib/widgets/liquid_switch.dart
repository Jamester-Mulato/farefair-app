import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// Spring-animated M3 toggle: the thumb stretches with a squash-and-stretch
/// liquid feel while it slides across the track, landing with a bouncy
/// [Curves.bounceOut] settle.
class LiquidSwitch extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color activeColor;

  const LiquidSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor = AppColors.primaryContainer,
  });

  @override
  State<LiquidSwitch> createState() => _LiquidSwitchState();
}

class _LiquidSwitchState extends State<LiquidSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _settle;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          // Travel finished: let the thumb morph back into a circle.
          setState(() {});
        }
      });
  }

  @override
  void didUpdateWidget(LiquidSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _settle.forward(from: 0);
      setState(() {}); // begin squash & stretch immediately
    }
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _handleTap() {
    Haptics.selection();
    widget.onChanged(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.value;
    final bool traveling = _settle.isAnimating;

    return Semantics(
      button: true,
      toggled: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
          width: 56,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: on
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      widget.activeColor,
                      Color.lerp(widget.activeColor, Colors.black, 0.12)!,
                    ],
                  )
                : null,
            color: on ? null : AppColors.surfaceContainerHighest,
            border: Border.all(
              color: on
                  ? Colors.white.withValues(alpha: 0.35)
                  : AppColors.outlineVariant.withValues(alpha: 0.5),
              width: 0.8,
            ),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: widget.activeColor.withValues(alpha: 0.35),
                      blurRadius: 10,
                      spreadRadius: 1,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 460),
            curve: Curves.bounceOut,
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedContainer(
              duration: Duration(milliseconds: traveling ? 200 : 260),
              curve: traveling ? Curves.easeOut : Curves.easeOutBack,
              width: traveling ? 30.0 : 24.0,
              height: traveling ? 22.0 : 24.0,
              decoration: BoxDecoration(
                color: on ? AppColors.onPrimary : AppColors.onSurfaceVariant,
                borderRadius: BorderRadius.circular(traveling ? 12 : 999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    on ? Icons.check : Icons.close,
                    key: ValueKey<bool>(on),
                    size: 14,
                    color: on ? widget.activeColor : AppColors.surface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
