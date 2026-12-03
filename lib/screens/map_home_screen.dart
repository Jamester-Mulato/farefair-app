import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../routing/liquid_page_route.dart';
import '../services/location_tracking_service.dart';
import '../services/offline_map_service.dart';
import '../services/service_area_locator.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_logo.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/map_canvas_widget.dart';
import '../widgets/rolling_number_text.dart';
import 'choose_vehicle_screen.dart';

/// Fare Map home — an immersive sticky-fullscreen liquid glass experience.
/// A full-bleed custom-painted Agusan del Norte vector map runs edge to edge behind a
/// floating glass header deck and an expandable frosted fare estimator
/// sheet, harmonized with the app-wide glassmorphism, spring
/// micro-interactions and typography system.
class MapHomeScreen extends StatefulWidget {
  final TripState tripState;
  final Function(int)? onNavigateTab;

  /// Vertical breathing room reserved above the map HUD overlays for the
  /// floating header deck plus any transiently revealed status bar.
  static const double _headerClearance = 108;

  const MapHomeScreen({super.key, required this.tripState, this.onNavigateTab});

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen> {
  late final LocationTrackingService _location;

  @override
  void initState() {
    super.initState();
    // Real-world GPS: retained for the tab's whole lifetime. Only the map
    // layer listens for fixes (scoped ListenableBuilder below), so GPS
    // ticks never rebuild the header deck or the estimator sheet — the
    // Fare Map stays frame-perfect at 60/120 FPS.
    _location = LocationTrackingService.instance;
    _location.retain(); // Starts the permission-gated GPS stream.
    unawaited(OfflineMapService.instance.ensureDownloaded());
  }

  @override
  void dispose() {
    _location.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tripState = widget.tripState;
    // Demo route data comes from the active city's dataset.
    final demoRoute = tripState.cityProfile.demoRoute;
    final fareRange = tripState.calculateFareRange(demoRoute.distanceKm);
    final double minFare = fareRange['min']!;
    final double maxFare = fareRange['max']!;
    final vehicle = tripState.selectedVehicle;

    return Scaffold(
      backgroundColor: AppColors.surface,
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // ── Layer 1 · Full-bleed interactive liquid vector map ────────────
          Positioned.fill(
            // Scoped repaint zone: each Kalman fix rebuilds ONLY the map
            // layer (puck, trail, telemetry pills) — the glass header and
            // the estimator deck never re-layout on GPS ticks.
            child: RepaintBoundary(
              child: ListenableBuilder(
                listenable: _location,
                builder: (BuildContext context, _) => MapCanvasWidget(
                  originName: demoRoute.originName,
                  destinationName: demoRoute.destinationName,
                  distanceText:
                      '~${demoRoute.distanceKm.toStringAsFixed(1)} km',
                  centroLabel: tripState.cityProfile.centroLabel,
                  anchorLat: tripState.cityProfile.centerLat,
                  anchorLng: tripState.cityProfile.centerLng,
                  fareEstimateText:
                      '₱${minFare.toStringAsFixed(0)} – ₱${maxFare.toStringAsFixed(0)}',
                  statusTopOffset: MapHomeScreen._headerClearance,
                  showRouteCallout: false,
                  currentLocation: _location.currentPoint,
                ),
              ),
            ),
          ),

          // ── Layer 2 · Floating liquid glass header deck ───────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _FloatingHeaderDeck(tripState: tripState),
          ),

          // ── Layer 3 · Expandable fare estimator bottom sheet deck ────────
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _FareEstimatorSheet(
              tripState: tripState,
              minFare: minFare,
              maxFare: maxFare,
              vehicleIcon: vehicle.icon,
              headerClearance: MapHomeScreen._headerClearance,
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating frosted-glass brand deck harmonized with [FareFairAppBar]: brand
/// badge, FareFair wordmark with Agusan del Norte pill, live city subtitle, shared
/// city-selector action and profile badge. Wrapped in a top SafeArea so it
/// gracefully reflows when the sticky-immersive status bar reveals.
class _FloatingHeaderDeck extends StatelessWidget {
  final TripState tripState;

  const _FloatingHeaderDeck({required this.tripState});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        // Neat horizontal breathing margins on the left and right so the
        // rounded glass corners float clear of the screen edges.
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LiquidGlassContainer(
          // Header band mirroring the FareFairAppBar geometry used by the
          // Vehicles / Ordinances / History windows (60px header = 8px vertical
          // padding + 44px content row, identical 16px inner gutters) so every
          // tab's header aligns pixel-for-pixel — while the signature rounded
          // glass corners, the frosted blur (immersive map gliding beneath)
          // and the SafeArea status-bar clearance keep the floating deck
          // identity intact.
          tint: AppColors.surface,
          tintOpacity: 0.92,
          blurSigma: 18,
          borderRadius: BorderRadius.circular(22),
          borderColor: Colors.white.withValues(alpha: 0.35),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 8,
              offset: Offset(0, 1),
            ),
          ],
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                // Brand Logo Badge
                const FareFairLogoMark(),
                const SizedBox(width: 12),

                // Wordmark & Live City Subtitle (FittedBox compresses the
                // two-line brand lockup under extreme accessibility text
                // scaling, exactly like the FareFairAppBar lockup.)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'FareFair',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onSurface,
                                  height: 1.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'AGUSAN DEL NORTE',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on,
                              size: 13,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                tripState.selectedCity,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Right Actions
                IconButton(
                  tooltip: 'Select City / Municipality',
                  icon: const Icon(
                    Icons.tune,
                    color: AppColors.onSurfaceVariant,
                    size: 22,
                  ),
                  onPressed: () => FareFairAppBar.showCitySelector(
                    context,
                    tripState: tripState,
                  ),
                ),
                GestureDetector(
                  onTap: () => FareFairAppBar.showCitySelector(
                    context,
                    tripState: tripState,
                  ),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person,
                      color: AppColors.onPrimary,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Expandable frosted-glass fare estimator deck anchored above the glass
/// navigation bar: peek ↔ full expansion via an interactive springy drag
/// handle, staggered entrance choreography for the route inputs and rolling
/// telemetry readouts. The bottom SafeArea keeps the deck clear of both the
/// glass nav bar and any transiently revealed system navigation bar.
class _FareEstimatorSheet extends StatefulWidget {
  final TripState tripState;
  final double minFare;
  final double maxFare;
  final IconData vehicleIcon;
  final double headerClearance;

  const _FareEstimatorSheet({
    required this.tripState,
    required this.minFare,
    required this.maxFare,
    required this.vehicleIcon,
    required this.headerClearance,
  });

  @override
  State<_FareEstimatorSheet> createState() => _FareEstimatorSheetState();
}

class _FareEstimatorSheetState extends State<_FareEstimatorSheet> {
  bool _expanded = false;
  double? _dragHeight;

  /// Offline boundary resolver shared with the live recorder: the tricycle is
  /// read at barangay level, the five road classes at city/municipality level.
  final ServiceAreaLocator _locator = ServiceAreaLocator.instance;
  final LocationTrackingService _location = LocationTrackingService.instance;

  ServiceArea? _pickupArea;
  ServiceArea? _currentArea;
  bool _locatorReady = false;
  late String _vehicleId = widget.tripState.selectedVehicle.id;

  /// Last fix already resolved against the boundary pack (GPS ticks reuse the
  /// same object), so a stationary fix costs no polygon walk.
  LocationPoint? _lastResolvedPoint;

  @override
  void initState() {
    super.initState();
    _location.addListener(_onGpsFix);
    _loadServiceAreas();
  }

  @override
  void didUpdateWidget(covariant _FareEstimatorSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String id = widget.tripState.selectedVehicle.id;
    if (id == _vehicleId) return;
    // Switching transport changes the boundary level (barangay vs LGU), so a
    // pickup resolved for the previous vehicle no longer applies.
    _vehicleId = id;
    _pickupArea = null;
    _currentArea = null;
    _lastResolvedPoint = null;
    _resolveServiceAreas();
  }

  @override
  void dispose() {
    _location.removeListener(_onGpsFix);
    super.dispose();
  }

  Future<void> _loadServiceAreas() async {
    final bool ready = await _locator.ensureLoaded();
    if (!mounted) return;
    setState(() => _locatorReady = ready);
    _resolveServiceAreas();
  }

  void _onGpsFix() {
    if (!mounted) return;
    // The live recorder is pushed on top of this screen: the Fare Map is not
    // visible, so its deck and map must not rebuild on every fix. Everything
    // missed is caught up by `didChangeDependencies` when the route pops.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (_resolveServiceAreas()) setState(() {});
  }

  /// The first resolved area is the pickup, the newest is where the rider is
  /// now (the drop-off once the ride ends). Returns true when the readout
  /// actually changed so GPS ticks do not rebuild the deck needlessly.
  bool _resolveServiceAreas() {
    final LocationPoint? point = _location.currentPoint;
    if (point == null || !_locatorReady) return false;
    if (identical(point, _lastResolvedPoint)) return false;
    // First fix swaps "Locating…" for a real reading, even when that reading
    // lands outside the province.
    final bool firstFix = _lastResolvedPoint == null;
    _lastResolvedPoint = point;
    final ServiceArea? area = _locator.locateForVehicle(
      _vehicleId,
      point.lat,
      point.lng,
    );
    final bool changed =
        area?.pcode != _currentArea?.pcode ||
        area?.placeId != _currentArea?.placeId;
    final bool hadPickup = _pickupArea != null;
    _pickupArea ??= area;
    _currentArea = area;
    return firstFix || changed || (!hadPickup && _pickupArea != null);
  }

  /// Height reserved below the sheet for the glass nav bar / transient
  /// system navigation bar (exposed via MediaQuery under [Scaffold.extendBody]).
  double get _navClearance => MediaQuery.paddingOf(context).bottom;

  double get _availableHeight {
    final double screenH = MediaQuery.sizeOf(context).height;
    return math.max(220.0, screenH - widget.headerClearance - _navClearance);
  }

  double get _collapsedHeight => (_availableHeight * 0.48).clamp(220.0, 420.0);

  double get _expandedHeight => _availableHeight;

  void _toggleExpanded() {
    Haptics.selection();
    setState(() {
      _expanded = !_expanded;
      _dragHeight = null;
    });
  }

  void _onHandleDrag(DragUpdateDetails details) {
    final double delta = details.primaryDelta ?? 0;
    final double base =
        _dragHeight ?? (_expanded ? _expandedHeight : _collapsedHeight);
    setState(() {
      _dragHeight = (base - delta).clamp(
        _collapsedHeight * 0.9,
        _expandedHeight,
      );
    });
  }

  void _onHandleDragEnd(DragEndDetails details) {
    final double height = _dragHeight ?? _collapsedHeight;
    final double midpoint = (_collapsedHeight + _expandedHeight) / 2;
    final double velocity = details.primaryVelocity ?? 0;
    final bool shouldExpand = velocity < -240
        ? true
        : (velocity > 240 ? false : height > midpoint);
    Haptics.selection();
    setState(() {
      _expanded = shouldExpand;
      _dragHeight = null;
    });
  }

  void _openVehiclePicker() {
    Haptics.tap();
    Navigator.push(
      context,
      LiquidPageRoute(
        builder: (_) => ChooseVehicleScreen(tripState: widget.tripState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double height =
        _dragHeight ?? (_expanded ? _expandedHeight : _collapsedHeight);

    // Detected boundaries name the ride. A tricycle resolves to a barangay, the
    // five road classes to a city or municipality; when the boundary pack or a
    // GPS fix is unavailable the active city's sample route is shown instead.
    final bool barangayLevel =
        ServiceAreaLocator.levelForVehicle(_vehicleId) ==
        ServiceAreaLevel.barangay;
    final String outsideLabel = barangayLevel
        ? 'Outside Cabadbaran City'
        : 'Outside Agusan del Norte';
    final bool waitingForFix = _locatorReady && _location.currentPoint == null;
    final String? pickupCaption = !_locatorReady
        ? null
        : waitingForFix
        ? 'Waiting for a GPS fix'
        : _pickupArea == null
        ? 'Outside the licensed area'
        : (barangayLevel
              ? 'Detected barangay'
              : 'Detected city or municipality');
    final String pickupValue = !_locatorReady
        ? widget.tripState.cityProfile.demoRoute.originName
        : waitingForFix
        ? 'Locating…'
        : _pickupArea?.label ?? outsideLabel;
    final String dropoffValue = !_locatorReady
        ? widget.tripState.cityProfile.demoRoute.destinationName
        : waitingForFix
        ? 'Locating…'
        : _currentArea?.label ?? outsideLabel;

    // The deck itself is the footer's container background: one single,
    // unmodified real glass container extending flush to the physical
    // screen bottom — and behind the navigation bar's rounded corners.
    // No solidified fill zones, no shims, no artificial patches: whatever
    // the rounded corners reveal is this genuine deck surface, exactly as
    // the other tabs reveal their own scaffold containers.
    final double footerInset = MediaQuery.paddingOf(context).bottom;
    return AnimatedContainer(
      duration: _dragHeight == null
          ? const Duration(milliseconds: 520)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      height: height + footerInset,
      child: LiquidGlassContainer(
        tint: AppColors.surfaceWarmCard,
        // The deck's own natural frosted glass — identical edge to edge,
        // the exact same container the rest of the deck is built from.
        tintOpacity: 0.92,
        blurSigma: 18,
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Interactive grab-expanding drag handle.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: _onHandleDrag,
              onVerticalDragEnd: _onHandleDragEnd,
              onTap: _toggleExpanded,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 6),
                child: Center(child: LiquidDragHandle()),
              ),
            ),

            // Scrollable estimator content gliding under the glass roof.
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, 4, 20, footerInset + 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Machine Learning Offline Model Badge
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 60),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.model_training,
                              color: AppColors.onSecondaryContainer,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Local offline ML estimator',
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
                    const SizedBox(height: 8),
                    const _OfflineMapBadge(),
                    const SizedBox(height: 14),

                    // Primary Value Headline & Sub-description
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 120),
                      child: const Text(
                        'Know the fair price before you pay',
                        style: AppTypography.headlineLg,
                      ),
                    ),
                    const SizedBox(height: 8),
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 160),
                      child: const Text(
                        'FareFair calculates Cabadbaran tricycle fares from the city'
                        's published tariff, using distance, passenger count and the active city matrix.',
                        style: AppTypography.bodyMd,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Route Input · Origin (staggered entrance)
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 200),
                      child: _RouteFieldCard(
                        badgeColor: AppColors.primary,
                        badgeIcon: Icons.trip_origin,
                        label: 'PICKUP POINT',
                        value: pickupValue,
                        caption: pickupCaption,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Route Input · Destination (staggered entrance)
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 240),
                      child: _RouteFieldCard(
                        badgeColor: AppColors.tertiaryContainer,
                        badgeIcon: Icons.location_on,
                        label: 'DROPOFF POINT',
                        value: dropoffValue,
                        caption: _locatorReady ? 'Live GPS fix' : null,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Mode Picker Chip (staggered entrance)
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 280),
                      child: _ModePickerChip(
                        icon: widget.vehicleIcon,
                        value: widget.tripState.selectedVehicle.name,
                        onTap: _openVehiclePicker,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Rolling telemetry: distance + customary fare corridor.
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 320),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TelemetryChip(
                              icon: Icons.route,
                              label: 'Distance',
                              value: '~3.8 km',
                              valueColor: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _TelemetryChip(
                              icon: Icons.payments_outlined,
                              label: 'Customary fare',
                              value:
                                  '₱${widget.minFare.toStringAsFixed(0)} – ₱${widget.maxFare.toStringAsFixed(0)}',
                              valueColor: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Quick Mode Preview — the app prices the tricycle only.
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 360),
                      child: _buildQuickModeCard(
                        icon: Icons.electric_rickshaw,
                        title: 'Tricycle',
                        priceText:
                            'From ₱${widget.tripState.vehicleWithCityFares('tricycle').minFare.toStringAsFixed(0)}',
                        priceColor: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Liquid Elastic CTA Button
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 400),
                      child: LiquidPressButton(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        glowColor: AppColors.primary,
                        height: 54,
                        borderRadius: 18,
                        onPressed: _openVehiclePicker,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Start trip', style: AppTypography.labelLg),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Friendly Civic Vehicle Inclusivity Subtext
                    EntranceAnimation(
                      delay: const Duration(milliseconds: 440),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified,
                            size: 16,
                            color: AppColors.secondary,
                          ),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Priced from the Cabadbaran tricycle fare matrix',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTypography.labelSm,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickModeCard({
    required IconData icon,
    required String title,
    required String priceText,
    required Color priceColor,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _openVehiclePicker,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  // Shrink the label to fit narrow chips instead of clipping
                  // it to "From ₱…" on small screens.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      priceText,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: priceColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Frosted micro telemetry card with a rolling odometer-style value readout.
/// Small, honest status for the province pack. It stays out of the way once
/// the map is ready and never blocks the fare estimator.
class _OfflineMapBadge extends StatelessWidget {
  const _OfflineMapBadge();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<OfflineMapState>(
      valueListenable: OfflineMapService.instance.state,
      builder: (BuildContext context, OfflineMapState state, _) {
        if (state.phase == OfflineMapPhase.idle ||
            state.phase == OfflineMapPhase.checking) {
          return const SizedBox.shrink();
        }
        final bool ready = state.phase == OfflineMapPhase.ready;
        final bool failed = state.phase == OfflineMapPhase.failed;
        final Color background = ready
            ? AppColors.secondaryContainer
            : failed
            ? AppColors.errorContainer
            : AppColors.surfaceContainerHighest;
        final Color foreground = ready
            ? AppColors.onSecondaryContainer
            : failed
            ? AppColors.onErrorContainer
            : AppColors.onSurfaceVariant;
        final IconData icon = ready
            ? Icons.cloud_done
            : failed
            ? Icons.cloud_off
            : Icons.cloud_download;
        final String label = ready
            ? 'Agusan del Norte offline map ready'
            : failed
            ? 'Offline map unavailable'
            : state.message.isNotEmpty
            ? state.message
            : 'Saving Agusan del Norte offline…';
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 15, color: foreground),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TelemetryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;

  const _TelemetryChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // FittedBox: extreme accessibility text scaling compresses the
          // metric readout instead of overflowing the chip.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RollingNumberText(
              value: value,
              style: AppTypography.labelMd.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frosted route input field card with a colored badge and overline label.
class _RouteFieldCard extends StatelessWidget {
  final Color badgeColor;
  final IconData badgeIcon;
  final String label;
  final String value;

  /// Optional provenance line (e.g. "Detected barangay") shown beside the
  /// field label.
  final String? caption;

  const _RouteFieldCard({
    required this.badgeColor,
    required this.badgeIcon,
    required this.label,
    required this.value,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.45),
          width: 0.8,
        ),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 6)],
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
            child: Icon(badgeIcon, size: 15, color: AppColors.onPrimary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (caption != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onSurfaceVariant.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMd.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurface,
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

/// Tappable mode-of-transport picker chip summarizing the selected vehicle.
class _ModePickerChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  const _ModePickerChip({
    required this.icon,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.secondaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 15, color: AppColors.surface),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MODE OF TRANSPORT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMd.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
