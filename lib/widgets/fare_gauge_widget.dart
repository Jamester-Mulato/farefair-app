import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Customary fare spectrum gauge. The multi-zone track fills from left to
/// right over 1.2s ([Curves.decelerate]) when the result screen appears, and
/// the target benchmark zone carries a pulsating marker.
class FareGaugeWidget extends StatefulWidget {
  final double minFare;
  final double maxFare;

  const FareGaugeWidget({
    super.key,
    required this.minFare,
    required this.maxFare,
  });

  @override
  State<FareGaugeWidget> createState() => _FareGaugeWidgetState();
}

class _FareGaugeWidgetState extends State<FareGaugeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _markerPulse;

  @override
  void initState() {
    super.initState();
    _markerPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _markerPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Typical range gauge',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSm,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Customary: ₱${widget.minFare.toStringAsFixed(0)} – ₱${(widget.maxFare + 7).toStringAsFixed(0)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Animated spectrum: the multi-zone track fills left → right.
        RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.decelerate,
            builder: (context, fill, _) {
              return SizedBox(
                height: 12,
                width: double.infinity,
                child: Stack(
                  children: [
                    // Empty track behind the reveal.
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    // Revealed spectrum, growing from the left.
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Align(
                          alignment: Alignment.centerLeft,
                          widthFactor:
                              math.min(1.0, math.max(0.001, fill)),
                          child: SizedBox(
                            width: constraints.maxWidth,
                            child: _buildSpectrum(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),

        // Tick marks & labels
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '₱${(widget.minFare - 10).clamp(10, 9999).toStringAsFixed(0)} min',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSm,
              ),
            ),
            Flexible(
              child: Text(
                '₱${widget.minFare.toStringAsFixed(0)}–₱${widget.maxFare.toStringAsFixed(0)} Target',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: Text(
                '₱${(widget.maxFare + 15).toStringAsFixed(0)}+ Risk',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.tertiaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSpectrum() {
    return Row(
      children: [
        // Low Zone (20%)
        Expanded(
          flex: 20,
          child: Container(
            color: AppColors.secondaryFixed.withValues(alpha: 0.75),
          ),
        ),
        // Standard Fair Estimate Zone (50%) with pulsating marker
        Expanded(flex: 50, child: _buildTargetZone()),
        // Caution / Negotiated (15%)
        Expanded(flex: 15, child: Container(color: AppColors.tertiaryFixed)),
        // Overcharge risk (>15%)
        Expanded(flex: 15, child: Container(color: AppColors.errorContainer)),
      ],
    );
  }

  /// Target benchmark zone carrying the pulsating marker indicator.
  Widget _buildTargetZone() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final markerX = constraints.maxWidth * 0.55;
        return Stack(
          children: [
            Container(color: AppColors.primaryContainer),
            Positioned(
              left: 12,
              right: 18,
              top: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _markerPulse,
              builder: (context, _) {
                final pulse = math.sin(_markerPulse.value * math.pi);
                return Positioned(
                  left: markerX - 5,
                  top: -2.5,
                  bottom: -2.5,
                  child: Container(
                    width: 10,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary
                              .withValues(alpha: (0.30 + 0.45 * pulse).clamp(0.0, 1.0)),
                          blurRadius: 4 + 12 * pulse,
                          spreadRadius: 1 + 4 * pulse,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
