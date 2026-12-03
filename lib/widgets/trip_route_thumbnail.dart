import 'package:flutter/material.dart';

import '../models/trip_record.dart';
import '../routing/liquid_page_route.dart';
import '../services/city_registry.dart';
import '../services/location_tracking_service.dart';
import '../services/trip_analysis.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/map_canvas_widget.dart';
import '../widgets/trip_fare_check_card.dart';
import '../screens/fare_result_screen.dart';

/// Exact recorded distance covered, with meaningless trailing zeros
/// trimmed ("3.8", "2.73") — the single shared formatter behind history
/// cards, replay map badges and distance readouts.
String formatRecordedKm(double km) {
  String trimmed = km.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  if (trimmed.endsWith('.')) {
    trimmed = trimmed.substring(0, trimmed.length - 1);
  }
  return trimmed;
}

/// Compact vector mini-map of a recorded trip's trajectory, embedded in each
/// Trip History card. Renders the actual recorded GPS corridor with micro
/// origin/destination pins inside a rounded, repaint-isolated canvas.
class TripRouteThumbnail extends StatelessWidget {
  final TripRecord trip;

  const TripRouteThumbnail({super.key, required this.trip});

  @override
  Widget build(BuildContext context) {
    final trail = trip.routePoints.isNotEmpty
        ? trip.routePoints
              .map(
                (p) => LocationPoint(
                  lat: p.lat,
                  lng: p.lng,
                  heading: 0,
                  speedMps: 0,
                  accuracy: 0,
                  timestampMs: p.recordedAtMs ?? 0,
                ),
              )
              .toList()
        : syntheticTrailForTrip(
            trip.id,
            trip.distanceKm,
            // Anchor the stylized pseudo-route at the trip's own city when
            // the dataset knows it (active focus city center otherwise).
            anchorLat: CityRegistry.instance
                .profileByDisplayName(trip.city)
                ?.centerLat,
            anchorLng: CityRegistry.instance
                .profileByDisplayName(trip.city)
                ?.centerLng,
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        height: 72,
        child: RepaintBoundary(
          child: CustomPaint(painter: TripRouteThumbnailPainter(trail: trail)),
        ),
      ),
    );
  }
}

/// Painter behind [TripRouteThumbnail]: soft grid backdrop, route glow +
/// casing and micro milestone pins.
class TripRouteThumbnailPainter extends CustomPainter {
  final List<LocationPoint> trail;

  TripRouteThumbnailPainter({required this.trail});

  @override
  void paint(Canvas canvas, Size size) {
    // Soft basemap backdrop with a subtle street grid.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFFEEF4FF),
    );
    final Paint gridPaint = Paint()
      ..color = const Color(0xFFE2ECFF)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height * 0.33),
      Offset(size.width, size.height * 0.33),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.66),
      Offset(size.width, size.height * 0.66),
      gridPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.4, 0),
      Offset(size.width * 0.4, size.height),
      gridPaint,
    );

    final List<Offset> projected = fitTrailToBox(trail, size, paddingPx: 11.0);
    if (projected.length < 2) return;

    final Path routePath = Path()
      ..moveTo(projected.first.dx, projected.first.dy);
    for (final Offset p in projected.skip(1)) {
      routePath.lineTo(p.dx, p.dy);
    }

    canvas.drawPath(
      routePath,
      Paint()
        ..color = AppColors.secondary.withValues(alpha: 0.35)
        ..strokeWidth = 4.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      routePath,
      Paint()
        ..color = const Color(0xFF23422A)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    _drawMicroPin(canvas, projected.first, AppColors.primary);
    _drawMicroPin(canvas, projected.last, AppColors.tertiaryContainer);
  }

  void _drawMicroPin(Canvas canvas, Offset anchor, Color color) {
    canvas.drawCircle(anchor, 3.4, Paint()..color = color);
    canvas.drawCircle(anchor, 1.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant TripRouteThumbnailPainter oldDelegate) {
    return !identical(oldDelegate.trail, trail);
  }
}

/// Liquid glass route replay sheet: full interactive Mindanao map with the
/// recorded trajectory, milestone pins and a segment breakdown. Launched by
/// tapping any trip history card.
class TripRouteReplaySheet extends StatefulWidget {
  final TripRecord trip;
  final TripState tripState;

  const TripRouteReplaySheet({
    super.key,
    required this.trip,
    required this.tripState,
  });

  @override
  State<TripRouteReplaySheet> createState() => _TripRouteReplaySheetState();
}

class _TripRouteReplaySheetState extends State<TripRouteReplaySheet> {
  @override
  Widget build(BuildContext context) {
    final TripRecord trip = widget.trip;
    final TripState tripState = widget.tripState;
    final List<LocationPoint> trail = trip.routePoints.isNotEmpty
        ? trip.routePoints
              .map(
                (p) => LocationPoint(
                  lat: p.lat,
                  lng: p.lng,
                  heading: 0,
                  speedMps: 0,
                  accuracy: 0,
                  timestampMs: p.recordedAtMs ?? 0,
                ),
              )
              .toList()
        : syntheticTrailForTrip(
            trip.id,
            trip.distanceKm,
            // Anchor the stylized pseudo-route at the trip's own city when
            // the dataset knows it (active focus city center otherwise).
            anchorLat: CityRegistry.instance
                .profileByDisplayName(trip.city)
                ?.centerLat,
            anchorLng: CityRegistry.instance
                .profileByDisplayName(trip.city)
                ?.centerLng,
          );
    final double avgSpeedKmh = trip.durationSeconds > 0
        ? (trip.distanceKm / (trip.durationSeconds / 3600.0))
        : 0.0;
    // Deterministic, on-device fare check. No network, no provider: the same
    // rules the backend runs, so the card also appears in airplane mode.
    final TripAnalysis analysis = analyzeTripRecord(trip);

    return LiquidGlassContainer(
      tint: AppColors.surfaceWarmCard,
      tintOpacity: 0.94,
      blurSigma: 14,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      borderColor: Colors.white.withValues(alpha: 0.60),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 24,
          offset: Offset(0, -6),
        ),
      ],
      padding: EdgeInsets.zero,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: LiquidDragHandle()),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(trip.vehicle.icon, size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${trip.origin} → ${trip.destination}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineSm,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 300,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Actual recorded GPS corridor — auto-fitted so Point
                      // A, Point B and the full distance line stay framed.
                      MapCanvasWidget(
                        height: 300,
                        originName: trip.origin,
                        destinationName: trip.destination,
                        distanceText: '${formatRecordedKm(trip.distanceKm)} km',
                        trail: trail,
                        showHudOverlays: false,
                        showRouteCallout: false,
                        statusTopOffset: 14,
                        // Automatic bounding-box camera fit.
                        fitToBounds: true,
                        // A saved trip is about the travelled distance line:
                        // no LGU / barangay polygons over the replay.
                        showBoundaries: false,
                        // Compact zoom pills (pinch stays live too).
                        showZoomControls: true,
                      ),
                      // Centered live distance readout riding on the map:
                      // the exact recorded distance over its route line.
                      Positioned(
                        // Clear of the Mapbox wordmark in the bottom-left
                        // corner so the two never print over each other.
                        bottom: 34,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: LiquidGlassContainer(
                            tint: AppColors.inverseSurface,
                            tintOpacity: 0.92,
                            blurSigma: 12,
                            borderRadius: BorderRadius.circular(999),
                            borderColor: Colors.white.withValues(alpha: 0.35),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.route,
                                  size: 15,
                                  color: AppColors.secondaryFixed,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '${formatRecordedKm(trip.distanceKm)} km recorded',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.inverseOnSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ReplayMetricChip(
                    icon: Icons.route,
                    label: 'Distance',
                    value: '${formatRecordedKm(trip.distanceKm)} km',
                  ),
                  ReplayMetricChip(
                    icon: Icons.schedule,
                    label: 'Duration',
                    value: trip.formattedDuration,
                  ),
                  ReplayMetricChip(
                    icon: Icons.speed,
                    label: 'Avg speed',
                    value: '${avgSpeedKmh.toStringAsFixed(1)} km/h',
                  ),
                  ReplayMetricChip(
                    icon: Icons.payments_outlined,
                    label: 'Fare range',
                    value: trip.fareRangeString,
                  ),
                  ReplayMetricChip(
                    icon: trip.vehicle.icon,
                    label: 'Mode',
                    value: trip.vehicle.name,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TripFareCheckCard(analysis: analysis),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: LiquidPressButton(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  height: 50,
                  borderRadius: 16,
                  onPressed: () {
                    Haptics.tap();
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      LiquidPageRoute(
                        builder: (_) => FareResultScreen(
                          tripState: tripState,
                          tripRecord: trip,
                        ),
                      ),
                    );
                  },
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Open official fare receipt',
                          style: AppTypography.labelLg,
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.receipt_long, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frosted metric badge used by the replay sheet breakdown (Lead-Expand-Trail
/// discipline: flexible label + FittedBox value so extreme accessibility
/// scaling never overflows).
class ReplayMetricChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const ReplayMetricChip({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: AppTypography.labelMd.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
