import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/vehicle_type.dart';
import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// Interactive paratransit vehicle card: elastic scale pop on selection, an
/// animated glow border in [AppColors.primaryContainer], a morphing
/// checkmark badge (scale + rotation), and a subtle idle breathing float.
class VehicleCardWidget extends StatefulWidget {
  final VehicleInfo vehicle;
  final bool isSelected;
  final ValueChanged<VehicleInfo>? onSelect;

  /// Shared-element tag. Only the selected card joins the hero flight, so
  /// the tag stays unique within a route.
  final String? heroTag;

  const VehicleCardWidget({
    super.key,
    required this.vehicle,
    required this.isSelected,
    this.onSelect,
    this.heroTag,
  });

  @override
  State<VehicleCardWidget> createState() => _VehicleCardWidgetState();
}

class _VehicleCardWidgetState extends State<VehicleCardWidget>
    with TickerProviderStateMixin {
  late final AnimationController _pop;
  late final AnimationController _breath;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pop.dispose();
    _breath.dispose();
    super.dispose();
  }

  void _handleTap() {
    Haptics.selection();
    // Elastic pop on every tap; selection state itself drives colors/border.
    _pop.forward(from: 0);
    widget.onSelect?.call(widget.vehicle);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.isSelected;
    final vehicle = widget.vehicle;

    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_pop, _breath]),
          child: _buildCard(selected, vehicle),
          builder: (context, child) {
            // Elastic pop: anticipation dip, overshoot, settle.
            double popScale = 1.0;
            if (!_pop.isDismissed) {
              popScale = Tween<double>(begin: 0.92, end: 1.0)
                  .transform(Curves.elasticOut.transform(_pop.value));
            }
            // Gentle breathing scale for the whole card.
            final float = math.sin(_breath.value * math.pi);
            final breathScale = 1.0 + float * 0.012 * (selected ? 1.6 : 1.0);

            return Transform.scale(
              scale: popScale * breathScale,
              child: child,
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard(bool selected, VehicleInfo vehicle) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.activeCardBg
            : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.primaryContainer : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: [
          if (selected)
            BoxShadow(
              color: AppColors.primaryContainer.withValues(alpha: 0.38),
              blurRadius: 18,
              spreadRadius: 2,
              offset: const Offset(0, 3),
            )
          else
            const BoxShadow(
              color: Color(0x08000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Morphing checkmark badge in the top-right corner.
          Positioned(
            top: 0,
            right: 2,
            child: IgnorePointer(
              child: AnimatedScale(
                scale: selected ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                curve: selected ? Curves.easeOutBack : Curves.easeInCubic,
                child: AnimatedRotation(
                  turns: selected ? 0.0 : -0.4,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      color: AppColors.onPrimary,
                      size: 14,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Content with idle floating icon.
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _breath,
                child: _buildIconCircle(selected, vehicle),
                builder: (context, child) {
                  final float = math.sin(_breath.value * math.pi);
                  return Transform.translate(
                    offset: Offset(0, -float * 1.8),
                    child: child,
                  );
                },
              ),
              const SizedBox(height: 8),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.primary : AppColors.onSurface,
                    height: 1.15,
                  ),
                  child: Text(
                    vehicle.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconCircle(bool selected, VehicleInfo vehicle) {
    Widget circle = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: selected
            ? AppColors.secondaryFixed.withValues(alpha: 0.5)
            : AppColors.surfaceContainerHigh,
        shape: BoxShape.circle,
      ),
      child: Icon(
        vehicle.icon,
        size: 24,
        color: selected ? AppColors.primary : AppColors.onSurfaceVariant,
      ),
    );

    // Only the selected card flies to the next screen.
    if (widget.heroTag != null && selected) {
      circle = Hero(tag: widget.heroTag!, child: circle);
    }
    return circle;
  }
}
