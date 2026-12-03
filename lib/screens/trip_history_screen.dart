import 'dart:async';

import 'package:flutter/material.dart';

import '../models/trip_record.dart';
import '../services/sync_service.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/rolling_number_text.dart';
import '../widgets/trip_route_thumbnail.dart';

class TripHistoryScreen extends StatelessWidget {
  final TripState tripState;

  const TripHistoryScreen({
    super.key,
    required this.tripState,
  });

  @override
  Widget build(BuildContext context) {
    final history = tripState.tripHistory;
    final totalKm = history.fold<double>(0.0, (sum, t) => sum + t.distanceKm);

    return Scaffold(
      backgroundColor: AppColors.surface,
      // True edge-to-edge: the scaffold surface and translucent glass app bar
      // bleed to the physical top of the screen; the body SafeArea keeps the
      // scroll content clear of the bar zones revealed on edge swipes.
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        title: 'Trip History',
        tripState: tripState,
      ),
      body: SafeArea(
        child: history.isEmpty
            // Zero-overflow guard: centers the empty state when it fits and
            // scrolls it when extreme accessibility scaling outgrows the
            // viewport (never a RenderFlex overflow).
            ? LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: Center(
                      child: EntranceAnimation(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.history_rounded,
                                size: 40,
                                color: AppColors.outline,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No Trips Recorded Yet',
                              textAlign: TextAlign.center,
                              style: AppTypography.headlineSm,
                            ),
                            const SizedBox(height: 6),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 40),
                              child: Text(
                                'Your calculated fares and live-recorded Agusan del Norte trips will appear here.',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodyMd,
                              ),
                            ),
                            const SizedBox(height: 18),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final int added =
                                    await tripState.importLegacyHistory();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      added == 0
                                          ? 'No older trips were found on this device.'
                                          : 'Found $added older trip${added == 1 ? '' : 's'}. Syncing now...',
                                    ),
                                  ),
                                );
                                if (added > 0) {
                                  unawaited(SyncService.instance.syncNow());
                                }
                              },
                              icon: const Icon(Icons.manage_search_rounded),
                              label: const Text(
                                'Scan for trips from older versions',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SyncStatusCard(tripState: tripState),
                    const SizedBox(height: 14),

                    // Glass Summary Metric Deck
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 40),
                      child: LiquidGlassContainer(
                        tint: AppColors.surfaceContainerLowest,
                        tintOpacity: 0.90,
                        borderRadius: BorderRadius.circular(20),
                        padding: const EdgeInsets.all(18),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0C000000),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('Total Rides',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelSm),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: RollingNumberText(
                                        value: '${history.length}',
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                  width: 1,
                                  color: AppColors.outlineVariant),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text('Total Distance',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelSm),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          RollingNumberText(
                                            value: formatRecordedKm(totalKm),
                                            style: const TextStyle(
                                              fontSize: 22,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          const Text(
                                            ' km',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Saved Trips Header & Clear Action
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 80),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${history.length} SAVED TRIPS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSurfaceVariant,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              Haptics.selection();
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: AppColors.surfaceContainerLowest,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20)),
                                  title: const Text('Clear All Trips?',
                                      style: AppTypography.headlineSm),
                                  content: const SingleChildScrollView(
                                    physics: BouncingScrollPhysics(),
                                    child: Text(
                                      'This will remove all saved trip receipts and telemetry records from your local history.',
                                      style: AppTypography.bodyMd,
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cancel',
                                          style: TextStyle(
                                              color: AppColors.outline)),
                                    ),
                                    FilledButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        tripState.clearHistory();
                                        Haptics.success();
                                      },
                                      style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.error),
                                      child: const Text('Clear All'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            icon: const Icon(Icons.delete_outline,
                                size: 16, color: AppColors.error),
                            label: const Text(
                              'Clear all',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Trip List Cards with Staggered Entrance
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: history.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final trip = history[index];
                        final v = trip.vehicle;

                        return EntranceAnimation(
                          delayFraction: (index * 0.08).clamp(0.0, 0.7),
                          child: GestureDetector(
                            onTap: () {
                              Haptics.selection();
                              _showRouteReplayModal(context, trip);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x08000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: AppColors.secondaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(v.icon,
                                                  size: 20,
                                                  color: AppColors.primary),
                                            ),
                                            const SizedBox(width: 10),
                                            Flexible(
                                              child: Text(v.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: AppTypography.labelMd),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          trip.fareRangeString,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Route Info with compact vector mini-map
                                  // of the recorded trajectory.
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TripRouteThumbnail(trip: trip),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Icon(Icons.trip_origin,
                                                    size: 13,
                                                    color:
                                                        AppColors.secondary),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    trip.origin,
                                                    style: AppTypography
                                                        .bodyMd
                                                        .copyWith(
                                                            color: AppColors
                                                                .onSurface),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(Icons.location_on,
                                                    size: 13,
                                                    color:
                                                        AppColors.tertiary),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    trip.destination,
                                                    style: AppTypography
                                                        .bodyMd
                                                        .copyWith(
                                                            color: AppColors
                                                                .onSurface),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Meta Chips (Wrap discipline: badges reflow
                                  // to extra lines on narrow phones instead of
                                  // overflowing the card horizontally.)
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceContainerLow,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${formatRecordedKm(trip.distanceKm)} km',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceContainerLow,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          trip.formattedDuration,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      if (trip.isDiscounted)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.secondaryFixed,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'Discounted',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  AppColors.onSecondaryFixed,
                                            ),
                                          ),
                                        ),
                                      if (trip.isPakyaw)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.tertiaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'Pakyaw Charter',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  /// Opens the liquid glass route replay sheet with the recorded trajectory
  /// and a full segment breakdown for this trip.
  void _showRouteReplayModal(BuildContext context, TripRecord trip) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (ctx) => TripRouteReplaySheet(trip: trip, tripState: tripState),
    );
  }
}

/// Live state of the reconciler: how many local trips the database does not
/// hold yet, when it last checked, and the last error. This is the visible half
/// of the back-and-forth check that keeps old records moving into the admin.
class _SyncStatusCard extends StatelessWidget {
  final TripState tripState;

  const _SyncStatusCard({required this.tripState});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: SyncService.instance.revision,
      builder: (context, _, _) {
        final int pending = SyncService.instance.pendingCount;
        final String? error = SyncService.instance.lastError;
        final DateTime? last = SyncService.instance.lastSyncAt;
        final bool failed = error != null;
        final bool waiting = pending > 0;
        final Color tone = failed
            ? AppColors.error
            : waiting
                ? AppColors.tertiary
                : AppColors.primary;
        final String title = failed
            ? 'Sync needs attention'
            : waiting
                ? '$pending trip${pending == 1 ? '' : 's'} waiting to sync'
                : 'All trips synced';
        final String subtitle = failed
            ? error
            : waiting
                ? 'The app checks the admin record every few seconds and retries automatically.'
                : last == null
                    ? 'No sync has run yet.'
                    : 'Last checked at ${_clock(last)}';

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tone.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  failed
                      ? Icons.sync_problem_rounded
                      : waiting
                          ? Icons.sync_rounded
                          : Icons.cloud_done_rounded,
                  color: tone,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.labelMd.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Scan for trips from older versions',
                icon: const Icon(Icons.manage_search_rounded, size: 20),
                onPressed: () async {
                  final int added = await tripState.importLegacyHistory();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        added == 0
                            ? 'No older trips were found on this device.'
                            : 'Found $added older trip${added == 1 ? '' : 's'}. Syncing now...',
                      ),
                    ),
                  );
                  if (added > 0) {
                    unawaited(SyncService.instance.syncNow());
                  }
                },
              ),
              TextButton(
                onPressed: () => unawaited(SyncService.instance.syncNow()),
                child: const Text('Sync now'),
              ),
            ],
          ),
        );
      },
    );
  }

  String _clock(DateTime value) {
    final DateTime local = value.toLocal();
    final String h = local.hour.toString().padLeft(2, '0');
    final String m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
