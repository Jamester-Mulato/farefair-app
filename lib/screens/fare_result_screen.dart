import 'package:flutter/material.dart';

import '../models/trip_record.dart';
import '../routing/liquid_page_route.dart';
import '../services/fare_overcharge.dart';
import '../services/fare_policy_view.dart';
import '../services/sync_service.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/fare_gauge_widget.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/overcharge_check_card.dart';
import 'trip_analysis_screen.dart';

class FareResultScreen extends StatefulWidget {
  final TripState tripState;
  final TripRecord tripRecord;

  const FareResultScreen({
    super.key,
    required this.tripState,
    required this.tripRecord,
  });

  @override
  State<FareResultScreen> createState() => _FareResultScreenState();
}

class _FareResultScreenState extends State<FareResultScreen> {
  bool _isSaved = false;

  /// The receipt being shown. Starts as the recorded trip and gains the amount
  /// the passenger typed, so saving keeps the overcharge evidence with it.
  late TripRecord _trip;

  /// The verdict the overcharge card last computed, so the receipt can offer
  /// the ride analysis exactly when a gap was found.
  OverchargeResult? _overcharge;

  @override
  void initState() {
    super.initState();
    _trip = widget.tripRecord;
    // Receipts reopened from the history tab replay an already-persisted
    // record — reflect it so the save action can never duplicate a trip.
    _isSaved = widget.tripState.tripHistory.any(
      (TripRecord t) => t.id == widget.tripRecord.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip;
    final vehicle = trip.vehicle;

    return Scaffold(
      backgroundColor: AppColors.surface,
      // True edge-to-edge: the scaffold surface and translucent glass app bar
      // bleed to the physical top of the screen; the body SafeArea keeps the
      // scroll content clear of the bar zones revealed on edge swipes.
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        title: 'Fare Result',
        showBackButton: true,
        onBack: () => Navigator.popUntil(context, (route) => route.isFirst),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Trip Completion Status Banner
              EntranceAnimation(
                delay: const Duration(milliseconds: 50),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle,
                          color: AppColors.onPrimary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Trip completed',
                              style: AppTypography.labelLg,
                            ),
                            Text(
                              'Estimated fair fare generated',
                              style: AppTypography.bodyMd,
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0A000000),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: const Text(
                            'Matina Zone',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Primary Hero Fare Card
              EntranceAnimation(
                delay: const Duration(milliseconds: 100),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Color(0x0A000000), blurRadius: 8),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: const [
                                Icon(
                                  Icons.verified,
                                  size: 18,
                                  color: AppColors.secondary,
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Fair price benchmark',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelMd,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                trip.fareBasis.isEmpty
                                    ? '${widget.tripState.cityProfile.displayName.split(',').first} Matrix'
                                    : trip.fareBasis,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Big Fare Display (FittedBox: extreme accessibility
                      // font scaling scales the hero figure down instead of
                      // triggering a RenderFlex overflow.)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          trip.fareRangeString,
                          style: AppTypography.displayLg.copyWith(
                            color: AppColors.primary,
                            fontSize: 34,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Fair price estimate based on ${trip.distanceKm} km ${vehicle.name.toLowerCase()} route in ${trip.city}',
                        style: AppTypography.bodyMd,
                      ),
                      const SizedBox(height: 16),

                      // Animated Visual Gauge / Customary Fare Spectrum
                      FareGaugeWidget(
                        minFare: trip.minCalculatedFare,
                        maxFare: trip.maxCalculatedFare,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Guidance / Advice Pill Callout
              EntranceAnimation(
                delay: const Duration(milliseconds: 150),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.tertiaryFixed,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.tips_and_updates,
                        size: 22,
                        color: AppColors.tertiary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Driver negotiation guidance',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.tertiary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Prepare exact change if possible. If driver requests significantly above ₱${(trip.maxCalculatedFare + 12).toStringAsFixed(0)}, kindly negotiate citing customary local distance.',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.onTertiaryFixed,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Trip Detail Breakdown Card
              EntranceAnimation(
                delay: const Duration(milliseconds: 200),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(color: Color(0x08000000), blurRadius: 6),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: const [
                          Expanded(
                            child: Text(
                              'Trip breakdown',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headlineSm,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.receipt_long,
                            color: AppColors.secondary,
                            size: 22,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(
                        height: 1,
                        color: AppColors.surfaceContainer,
                      ),
                      const SizedBox(height: 8),

                      _buildBreakdownRow(
                        icon: vehicle.icon,
                        label: 'Vehicle type',
                        value: '${vehicle.name} (${vehicle.tag})',
                      ),
                      _buildBreakdownRow(
                        icon: Icons.straighten,
                        label: 'Calculated distance',
                        value: '${trip.distanceKm} km',
                      ),
                      _buildBreakdownRow(
                        icon: Icons.schedule,
                        label: 'Recorded time',
                        value: trip.formattedDuration,
                      ),
                      _buildBreakdownRow(
                        icon: Icons.group,
                        label: 'Passengers',
                        value:
                            '${trip.passengerCount} ${trip.passengerCount == 1 ? "passenger" : "passengers"}',
                      ),
                      _buildBreakdownRow(
                        icon: Icons.badge_outlined,
                        label: 'Discount applied',
                        customValue: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: trip.isDiscounted
                                ? AppColors.secondaryFixed
                                : AppColors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            trip.isDiscounted
                                ? 'Student / PWD (-${FarePolicyView.forTrip(trip, widget.tripState.cityProfile).discountPercent}%)'
                                : 'None (Regular)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: trip.isDiscounted
                                  ? AppColors.onSecondaryFixed
                                  : AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      _buildBreakdownRow(
                        icon: Icons.commute,
                        label: 'Fare classification',
                        value: trip.isPakyaw
                            ? 'Special hire (Pakyaw charter)'
                            : 'Regular commute',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Rider-side overcharge check. Optional and never blocking: the
              // receipt is complete without it, and the verdict is computed
              // from the printed row, not from the amount shown above.
              EntranceAnimation(
                delay: const Duration(milliseconds: 220),
                child: OverchargeCheckCard(
                  trip: _trip,
                              onPaidChanged: (double? paid) => setState(() {
                    _trip = widget.tripRecord.withFarePaid(paid);
                  }),
                  onResultChanged: (OverchargeResult? result) =>
                      setState(() => _overcharge = result),
                ),
              ),
              const SizedBox(height: 12),

              // The ride read-back. It lives on the receipt, after the ride is
              // recorded, and it is offered most loudly when the payment check
              // actually found a gap.
              EntranceAnimation(
                delay: const Duration(milliseconds: 240),
                child: _AnalysisEntry(
                  overcharged:
                      _overcharge?.status == OverchargeStatus.overcharged,
                  onTap: () {
                    Haptics.selection();
                    Navigator.push(
                      context,
                      LiquidPageRoute(
                        builder: (_) => TripAnalysisScreen(
                          tripRecord: _trip,
                          paid: _trip.farePaid,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),

              // Bottom Actions (LiquidPressButton with auto-sheen effect)
              EntranceAnimation(
                delay: const Duration(milliseconds: 250),
                child: LiquidPressButton(
                  autoSheen: true,
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  glowColor: AppColors.primary,
                  height: 54,
                  borderRadius: 18,
                  onPressed: () {
                    Haptics.tap();
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.check, size: 20),
                        SizedBox(width: 8),
                        Text('Done', style: AppTypography.labelLg),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              EntranceAnimation(
                delay: const Duration(milliseconds: 300),
                child: TextButton.icon(
                  onPressed: _isSaved
                      ? null
                      : () {
                          Haptics.success();
                          // The one and only path into trip history: an
                          // explicit save on the official fare receipt.
                          widget.tripState.addTrip(_trip);
                          // Queue it for the study dataset. Offline is fine:
                          // the outbox retries on its own.
                          SyncService.instance.enqueue(_trip);
                          setState(() {
                            _isSaved = true;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Trip successfully saved to history!',
                              ),
                            ),
                          );
                        },
                  icon: Icon(
                    _isSaved
                        ? Icons.bookmark_added
                        : Icons.bookmark_add_outlined,
                    size: 20,
                    color: _isSaved ? AppColors.secondary : AppColors.primary,
                  ),
                  label: Text(
                    _isSaved
                        ? 'Saved to trip history!'
                        : 'Save to trip history',
                    style: AppTypography.labelMd.copyWith(
                      color: _isSaved ? AppColors.secondary : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBreakdownRow({
    required IconData icon,
    required String label,
    String? value,
    Widget? customValue,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.secondary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child:
                customValue ??
                Text(
                  value ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppTypography.labelMd.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

/// The receipt's doorway into the ride analysis.
///
/// Quiet by default; when the payment check found a gap it switches to a
/// filled card, because that is the moment a rider wants to know whether the
/// ride went the way the fare describes.
class _AnalysisEntry extends StatelessWidget {
  const _AnalysisEntry({required this.overcharged, required this.onTap});

  final bool overcharged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = overcharged ? AppColors.error : AppColors.primary;
    final Color background = overcharged
        ? AppColors.errorContainer
        : AppColors.surfaceContainerLowest;
    final Color border = overcharged
        ? const Color(0xFFF3B6B0)
        : AppColors.outlineVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 0.9),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.route_outlined, size: 17, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      overcharged
                          ? 'Analyze this ride'
                          : 'Read this ride back',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: overcharged
                            ? AppColors.error
                            : AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      overcharged
                          ? 'Compare the recorded trail with the ordinary road '
                                'route before you accept the gap.'
                          : 'Compare the recorded trail with the ordinary road '
                                'route for this fare.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right, size: 18, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}