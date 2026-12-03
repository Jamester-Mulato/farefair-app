import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_typography.dart';
import '../utils/haptics.dart';

/// Primary CTA with elastic squash-and-release scaling, a liquid sheen sweep,
/// radial press bloom, and glow elevation that expands on hover/press.
class LiquidPressButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? glowColor;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  /// Fire one sheen sweep on mount (e.g. when a fare calculation finishes).
  final bool autoSheen;

  const LiquidPressButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.backgroundColor = const Color(0xFF3A5A40),
    this.foregroundColor = const Color(0xFFFFFFFF),
    this.glowColor,
    this.height = 52,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.autoSheen = false,
  });

  @override
  State<LiquidPressButton> createState() => _LiquidPressButtonState();
}

class _LiquidPressButtonState extends State<LiquidPressButton>
    with TickerProviderStateMixin {
  late final AnimationController _press;
  late final AnimationController _sheen;
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _sheen = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    if (widget.autoSheen) {
      _sheen.forward();
    }
  }

  @override
  void dispose() {
    _press.dispose();
    _sheen.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    _press.animateTo(
      1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    );
  }

  void _onTapUp(TapUpDetails details) {
    // Elastic release: overshoots past 1.0 before settling back home.
    _press.animateTo(
      0.0,
      duration: const Duration(milliseconds: 800),
      curve: Curves.elasticOut,
    );
  }

  void _onTapCancel() {
    _press.animateTo(
      0.0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _onTap() {
    Haptics.tap();
    _sheen.forward(from: 0);
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final glow = widget.glowColor ?? widget.backgroundColor;

    return RepaintBoundary(
      child: Semantics(
        button: true,
        enabled: enabled,
        onTap: enabled ? widget.onPressed : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? _onTapDown : null,
          onTapUp: enabled ? _onTapUp : null,
          onTapCancel: enabled ? _onTapCancel : null,
          onTap: enabled ? _onTap : null,
          child: MouseRegion(
            cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
            onEnter: enabled ? (_) => setState(() => _hover = true) : null,
            onExit: (_) {
              if (_hover) setState(() => _hover = false);
            },
            child: AnimatedBuilder(
              animation: Listenable.merge([_press, _sheen]),
              child: Padding(
                padding: widget.padding,
                child: DefaultTextStyle(
                  style: AppTypography.labelLg
                      .copyWith(color: widget.foregroundColor),
                  child: IconTheme(
                    data: IconThemeData(
                      color: widget.foregroundColor,
                      size: 20,
                    ),
                    child: widget.child,
                  ),
                ),
              ),
              builder: (context, content) {
                final pressed = _press.value;
                final scale =
                    (1.0 - 0.055 * pressed) * (_hover && enabled ? 1.012 : 1.0);

                return Transform.scale(
                  scale: scale,
                  child: Container(
                    // Primary CTAs are permanently full-width by design (zero
                    // layout shift) so the elastic press and liquid sheen
                    // sweep never pop the button wider mid-tap.
                    width: double.infinity,
                    height: widget.height,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(widget.backgroundColor, Colors.white, 0.10)!,
                          Color.lerp(widget.backgroundColor, Colors.black, 0.16)!,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      boxShadow: [
                        BoxShadow(
                          color: glow.withValues(
                            alpha: enabled
                                ? (0.30 + 0.26 * pressed + (_hover ? 0.10 : 0)).clamp(0.0, 1.0)
                                : 0.05,
                          ),
                          blurRadius: 10 + 24 * pressed,
                          spreadRadius: 2 + 12 * pressed,
                          offset: Offset(0, 4 + 5 * pressed),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!_press.isDismissed) _buildPressBloom(),
                          if (!_sheen.isDismissed) _buildSheen(),
                          content!,
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Radial gradient bloom that floods the button while pressed.
  Widget _buildPressBloom() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Opacity(
          opacity: _press.value * 0.16,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [Colors.white, Color(0x00FFFFFF)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Liquid sheen: a rotated light bar sweeping across the CTA.
  Widget _buildSheen() {
    final t = _sheen.value;
    final envelope = math.sin(t * math.pi); // ease in & out
    return IgnorePointer(
      child: Opacity(
        opacity: envelope * 0.30,
        child: Align(
          alignment: Alignment(-2.3 + 4.6 * t, 0),
          child: Transform.rotate(
            angle: -math.pi / 8,
            child: Container(width: 58, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
