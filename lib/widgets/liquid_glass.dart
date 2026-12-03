import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// Semi-transparent frosted-glass surface: 16px backdrop blur, hairline
/// metallic border and a soft depth shadow. Used for floating sheets, the
/// HUD deck and the navigation bar to build glassmorphic depth layers.
class LiquidGlassContainer extends StatelessWidget {
  final Widget child;

  /// Base glass tint (drawn semi-transparent over the blurred backdrop).
  final Color tint;

  /// Opacity of [tint]. Lower values = more see-through glass.
  final double tintOpacity;

  final BorderRadius borderRadius;

  /// Backdrop blur strength in both axes.
  final double blurSigma;

  /// Shadow applied outside the glass clip for depth.
  final List<BoxShadow>? boxShadow;

  final EdgeInsetsGeometry? padding;

  /// Hairline metallic border color.
  final Color? borderColor;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    required this.tint,
    required this.borderRadius,
    this.tintOpacity = 0.74,
    this.blurSigma = 16,
    this.boxShadow,
    this.padding,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final hairline = borderColor ?? Colors.white.withValues(alpha: 0.55);

    // GPU perf guard: backdrop blur cost grows super-linearly with sigma.
    // Blur radii are clamped to the 8–14 sweet spot so frosted panels stay
    // frame-perfect on mid-tier GPUs at 60/120 FPS.
    final double effectiveBlurSigma = blurSigma.clamp(8.0, 14.0);

    // A near-opaque tint already conceals whatever sits behind the pane, so
    // the Gaussian pass adds no visible detail — it only costs a saveLayer and
    // a full-pane blur of the live map on every single map frame. HUD panels
    // run at 0.90–0.96 tint, so they take the cheap path and stay
    // pixel-identical.
    final bool backdropless = tintOpacity >= 0.88;

    final Widget pane = Container(
      padding: padding,
      decoration: BoxDecoration(
        // Subtle top-lit gradient keeps the pane reading like real glass.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tint.withValues(alpha: (tintOpacity + 0.05).clamp(0.0, 1.0)),
            tint.withValues(alpha: tintOpacity),
          ],
        ),
        borderRadius: borderRadius,
        border: Border.all(color: hairline, width: 0.8),
      ),
      child: child,
    );

    // Shadow lives outside the clip, otherwise ClipRRect would shave it off.
    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: backdropless
            ? pane
            : BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: effectiveBlurSigma,
                  sigmaY: effectiveBlurSigma,
                ),
                child: pane,
              ),
      ),
    );
  }
}

/// M3-style drag handle that playfully expands while grabbed, hinting that
/// the frosted sheet below it is interactive glass.
class LiquidDragHandle extends StatefulWidget {
  final Color color;
  final double width;

  const LiquidDragHandle({
    super.key,
    this.color = AppColors.outlineVariant,
    this.width = 36,
  });

  @override
  State<LiquidDragHandle> createState() => _LiquidDragHandleState();
}

class _LiquidDragHandleState extends State<LiquidDragHandle> {
  bool _grabbed = false;

  void _setGrabbed(bool value) {
    if (_grabbed == value) return;
    Haptics.selection();
    setState(() => _grabbed = value);
  }

  @override
  Widget build(BuildContext context) {
    final color = _grabbed
        ? Color.lerp(widget.color, AppColors.onSurface, 0.45)!
        : widget.color.withValues(alpha: 0.6);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setGrabbed(true),
      onTapUp: (_) => _setGrabbed(false),
      onTapCancel: () => _setGrabbed(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutBack,
        width: _grabbed ? widget.width + 18 : widget.width,
        height: _grabbed ? 5.5 : 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          boxShadow: _grabbed
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}
