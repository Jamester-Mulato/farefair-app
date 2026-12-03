import 'package:flutter/material.dart';

import '../routing/liquid_page_route.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/liquid_switch.dart';
import 'live_trip_recording_screen.dart';

class PassengerDetailsScreen extends StatefulWidget {
  final TripState tripState;

  const PassengerDetailsScreen({
    super.key,
    required this.tripState,
  });

  @override
  State<PassengerDetailsScreen> createState() => _PassengerDetailsScreenState();
}

class _PassengerDetailsScreenState extends State<PassengerDetailsScreen> {
  String get _seatStatusLabel {
    final count = widget.tripState.passengerCount;
    if (count == 1) return 'Single commuter';
    if (count == 2) return 'Two passengers';
    return '$count passengers (group)';
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.tripState;
    final vehicle = state.selectedVehicle;

    return Scaffold(
      backgroundColor: AppColors.surface,
      // True edge-to-edge: the scaffold surface and translucent glass app bar
      // bleed to the physical top of the screen; the body SafeArea keeps the
      // scroll content clear of the bar zones revealed on edge swipes.
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        title: 'Passenger Details',
        showBackButton: true,
        onBack: () => Navigator.pop(context),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Progress & Step Header
              EntranceAnimation(
                delay: const Duration(milliseconds: 50),
                child: Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Flexible(
                              child: Text(
                                'Step 2 of 2',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: const Text(
                        'Final setup',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTypography.labelSm,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Progress Bar (100%)
              EntranceAnimation(
                delay: const Duration(milliseconds: 90),
                child: Container(
                  height: 6,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Selected Vehicle Summary Card (With Hero flight)
              EntranceAnimation(
                delay: const Duration(milliseconds: 130),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Hero(
                        tag: 'selected-transport-hero',
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryFixed.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            vehicle.icon,
                            color: AppColors.primary,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Selected transport',
                              style: AppTypography.labelSm,
                            ),
                            Text(
                              vehicle.name,
                              style: AppTypography.headlineSm.copyWith(fontSize: 18),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Haptics.tap();
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.swap_horiz, size: 18, color: AppColors.primary),
                        label: const Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Section 1: Passenger Count Stepper Module
              EntranceAnimation(
                delay: const Duration(milliseconds: 180),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Color(0x08000000), blurRadius: 6),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Passenger count', style: AppTypography.labelLg),
                      const SizedBox(height: 2),
                      const Text('Number of paying riders traveling together', style: AppTypography.bodyMd),
                      const SizedBox(height: 14),

                      // Stepper row inside container
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: AppColors.surfaceContainerHigh,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.groups, color: AppColors.onSurface, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_seatStatusLabel, style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.w700)),
                                  const Text('Standard seat space', style: AppTypography.labelSm),
                                ],
                              ),
                            ),

                            // Numeric Stepper (+ and -)
                            Row(
                              children: [
                                IconButton(
                                  onPressed: state.passengerCount > 1
                                      ? () {
                                          Haptics.selection();
                                          setState(() {
                                            state.decrementPassengers();
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove, size: 20),
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.surface,
                                    disabledBackgroundColor: AppColors.surface.withValues(alpha: 0.4),
                                    foregroundColor: AppColors.onSurface,
                                    shape: const CircleBorder(),
                                  ),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    '${state.passengerCount}',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.displayLg.copyWith(fontSize: 26),
                                  ),
                                ),
                                IconButton(
                                  onPressed: state.passengerCount < state.maxPassengers
                                      ? () {
                                          Haptics.selection();
                                          setState(() {
                                            state.incrementPassengers();
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.add, size: 20),
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.primaryContainer,
                                    foregroundColor: AppColors.onPrimary,
                                    disabledBackgroundColor: AppColors.primaryContainer.withValues(alpha: 0.4),
                                    shape: const CircleBorder(),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Section 2: Trip Preferences
              EntranceAnimation(
                delay: const Duration(milliseconds: 230),
                child: const Text(
                  'TRIP PREFERENCES',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurfaceVariant,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Statutory discount with LiquidSwitch
              EntranceAnimation(
                delay: const Duration(milliseconds: 310),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Color(0x08000000), blurRadius: 6),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Flexible(
                                  child: Text(
                                    'Student / PWD / Senior',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelLg,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    '20% Off',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Statutory 20% fare discount mandated by Philippine Republic Acts. Valid ID required.',
                              style: AppTypography.bodyMd,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      LiquidSwitch(
                        value: state.isDiscounted,
                        activeColor: AppColors.primaryContainer,
                        onChanged: (val) {
                          setState(() {
                            state.toggleDiscount(val);
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Regulatory Information Banner
              EntranceAnimation(
                delay: const Duration(milliseconds: 350),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(Icons.verified, color: AppColors.primary, size: 22),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Official regulatory framework',
                              style: AppTypography.labelMd,
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Rates are computed from the Cabadbaran tricycle ordinance and the active city fare matrix.',
                              style: AppTypography.bodyMd,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Start Estimating Button (LiquidPressButton)
              EntranceAnimation(
                delay: const Duration(milliseconds: 390),
                child: LiquidPressButton(
                  backgroundColor: AppColors.primaryContainer,
                  foregroundColor: AppColors.onPrimary,
                  glowColor: AppColors.primaryContainer,
                  height: 54,
                  borderRadius: 18,
                  onPressed: () {
                    Navigator.push(
                      context,
                      LiquidPageRoute(
                        builder: (_) => LiveTripRecordingScreen(tripState: widget.tripState),
                      ),
                    );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text('Start estimating', style: AppTypography.labelLg),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Subtext
              EntranceAnimation(
                delay: const Duration(milliseconds: 430),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.lock, size: 15, color: AppColors.onSurfaceVariant),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Instant calculation • No login required',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.labelSm,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
