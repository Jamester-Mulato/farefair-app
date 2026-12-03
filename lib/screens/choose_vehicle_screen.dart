import 'package:flutter/material.dart';

import '../models/vehicle_type.dart';
import '../routing/liquid_page_route.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/vehicle_card_widget.dart';
import 'passenger_details_screen.dart';

class ChooseVehicleScreen extends StatefulWidget {
  final TripState tripState;

  const ChooseVehicleScreen({super.key, required this.tripState});

  @override
  State<ChooseVehicleScreen> createState() => _ChooseVehicleScreenState();
}

class _ChooseVehicleScreenState extends State<ChooseVehicleScreen> {
  late VehicleInfo _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.tripState.selectedVehicle;
  }

  @override
  Widget build(BuildContext context) {
    // City-adjusted catalog: the active city's fare matrix applied on top
    // of the compiled-in vehicle defaults (selection compares by id, so
    // re-priced instances keep the grid's selected state intact).
    final vehicles = widget.tripState.cityVehicles;

    return Scaffold(
      // Native container bleed: this surface IS what fills the navbar's
      // 24px top-rounded corners from behind (extendBody) — audited, zero
      // artificial patches, corner shims or colored overlays in this tab.
      backgroundColor: AppColors.surface,
      // True edge-to-edge: the scaffold surface and translucent glass app bar
      // bleed to the physical top of the screen; the body SafeArea keeps the
      // scroll content clear of the bar zones revealed on edge swipes.
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        tripState: widget.tripState,
        showBackButton: Navigator.canPop(context),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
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
                                'Step 1 of 2',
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
                        'Regulated Transit',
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

              // Progress Bar (50%)
              EntranceAnimation(
                delay: const Duration(milliseconds: 90),
                child: Container(
                  height: 6,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.5,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title & Subtitle
              EntranceAnimation(
                delay: const Duration(milliseconds: 130),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Select vehicle type',
                      style: AppTypography.headlineSm,
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Choose the transport you are riding',
                      style: AppTypography.bodyMd,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 3-Column Vehicle Grid using VehicleCardWidget
              EntranceAnimation(
                delay: const Duration(milliseconds: 180),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: vehicles.length,
                  itemBuilder: (context, index) {
                    final v = vehicles[index];
                    final isSelected = _selected.id == v.id;
                    return VehicleCardWidget(
                      vehicle: v,
                      isSelected: isSelected,
                      heroTag: isSelected ? 'selected-transport-hero' : null,
                      onSelect: (chosen) {
                        setState(() {
                          _selected = chosen;
                        });
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),

              // Regulatory Matrix Indicator Card
              EntranceAnimation(
                delay: const Duration(milliseconds: 240),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: AppColors.secondaryFixed,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user,
                          color: AppColors.onSecondaryFixed,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Cabadbaran LGU fare matrix',
                              style: AppTypography.labelMd,
                            ),
                            Text(
                              '20% statutory student, senior and PWD discount',
                              style: AppTypography.labelSm,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Next Button (LiquidPressButton)
              EntranceAnimation(
                delay: const Duration(milliseconds: 300),
                child: LiquidPressButton(
                  backgroundColor: AppColors.primaryContainer,
                  foregroundColor: AppColors.onPrimary,
                  glowColor: AppColors.primaryContainer,
                  height: 54,
                  borderRadius: 18,
                  onPressed: () {
                    widget.tripState.selectVehicle(_selected);
                    Navigator.push(
                      context,
                      LiquidPageRoute(
                        builder: (_) =>
                            PassengerDetailsScreen(tripState: widget.tripState),
                      ),
                    );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text('Next', style: AppTypography.labelLg),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
              // Bottom breathing room below the CTA. The floating navbar's
              // 68px height + system gesture inset is already provided
              // natively by the body SafeArea — the tab's own container
              // (not a patch) keeps bleeding behind the navbar corners.
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
