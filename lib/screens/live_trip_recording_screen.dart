import 'package:flutter/material.dart';

import '../models/fare_reference.dart';
import '../models/trip_record.dart';
import '../models/vehicle_type.dart';
import '../routing/liquid_page_route.dart';
import '../services/fare_matrix_selector.dart';
import '../services/fare_reference_repository.dart';
import '../services/location_tracking_service.dart';
import '../services/service_area_locator.dart';
import '../services/survey_mode.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/liquid_press_button.dart';
import '../widgets/map_canvas_widget.dart';
import '../widgets/printed_place_picker.dart';
import '../widgets/rolling_number_text.dart';
import 'fare_result_screen.dart';

class LiveTripRecordingScreen extends StatefulWidget {
  final TripState tripState;

  const LiveTripRecordingScreen({super.key, required this.tripState});

  @override
  State<LiveTripRecordingScreen> createState() =>
      _LiveTripRecordingScreenState();
}

class _LiveTripRecordingScreenState extends State<LiveTripRecordingScreen> {
  late final LocationTrackingService _tracking;
  late final VoidCallback _trackingListener;
  bool _followPuck = true;

  /// Offline boundary resolver (PSA/NAMRIA COD-AB). Resolves the pickup, the
  /// live position and the drop-off against the layer the selected vehicle is
  /// priced at: barangay for the tricycle, city/municipality for the five road
  /// classes.
  final ServiceAreaLocator _locator = ServiceAreaLocator.instance;
  ServiceArea? _pickupArea;
  ServiceArea? _currentArea;

  /// The drop-off label the rider chose from the printed matrix when the GPS
  /// could only locate the barangay. Null means the live position is used.
  ServiceArea? _declaredDropoff;

  /// Last fix that was resolved against the boundary pack. GPS ticks reuse the
  /// same [LocationPoint] object, so this skips redundant polygon walks while
  /// the rider is standing still.
  LocationPoint? _lastResolvedPoint;

  /// The bundled tariff pack, used to pick the governing matrix from the
  /// detected boundaries (ordinance table vs LTFRB guide vs corridor row).
  final FareReferenceRepository _fares = FareReferenceRepository.instance;
  FareReference? _reference;

  /// False when the boundary pack could not be read; the trip then prices the
  /// way it did before detection existed instead of blocking on missing data.
  bool _locatorReady = false;
  bool _locatorLoaded = false;

  /// Whether the recording card is minimized so the live map can be
  /// viewed expanded, full-bleed.
  bool _isCardMinimized = false;

  @override
  void initState() {
    super.initState();
    SurveyModeStore.mode.addListener(_onModeChanged);
    _startLiveTracking();
    _loadServiceAreas();
  }

  void _onModeChanged() {
    if (!mounted) return;
    // The fare bracket and the matrix label are derived from the current mode.
    setState(() {});
  }

  Future<void> _loadServiceAreas() async {
    final List<Object?> loaded = await Future.wait(<Future<Object?>>[
      _locator.ensureLoaded(),
      _fares.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _locatorReady = loaded[0] == true;
      _locatorLoaded = true;
      _reference = loaded[1] as FareReference?;
    });
    _resolveServiceAreas();
  }

  /// Resolves the live fix against the vehicle's boundary level. The first
  /// resolved area becomes the pickup; the newest resolved area is the live
  /// position, which becomes the drop-off when the trip is finalized.
  ///
  /// Returns true only when the visible readout changed, so a GPS tick that
  /// stays inside the same barangay/LGU rebuilds nothing above it.
  bool _resolveServiceAreas() {
    final LocationPoint? point = _tracking.currentPoint;
    if (point == null || !_locatorReady) return false;
    if (identical(point, _lastResolvedPoint)) return false;
    // The very first fix switches the panel from "waiting for GPS" to a real
    // reading, even when that reading is outside the licensed area.
    final bool firstFix = _lastResolvedPoint == null;
    _lastResolvedPoint = point;
    final ServiceArea? area = _locator.locateForVehicle(
      widget.tripState.selectedVehicle.id,
      point.lat,
      point.lng,
    );
    final bool changed =
        area?.pcode != _currentArea?.pcode ||
        area?.placeId != _currentArea?.placeId;
    // A chosen drop-off label belongs to the barangay it was chosen in. Once
    // the rider crosses into another barangay the choice is stale, so it is
    // dropped instead of pricing a row for a place they have left.
    final bool clearedChoice =
        _declaredDropoff != null && area?.pcode != _currentArea?.pcode;
    if (clearedChoice) _declaredDropoff = null;
    final bool hadPickup = _pickupArea != null;
    _pickupArea ??= area;
    _currentArea = area;
    return firstFix ||
        changed ||
        clearedChoice ||
        (!hadPickup && _pickupArea != null);
  }

  /// True once the shared GPS pipeline has at least one usable fix. Before
  /// that, an unresolved boundary means "still locating", never "outside".
  bool get _hasFix => _tracking.currentPoint != null;

  /// The pickup/drop-off pair in the terms the selected vehicle is priced in.
  TripServiceArea get _serviceArea {
    final VehicleInfo vehicle = widget.tripState.selectedVehicle;
    return TripServiceArea(
      level: ServiceAreaLocator.levelForVehicle(vehicle.id),
      vehicleLabel: vehicle.name,
      pickup: _pickupArea,
      dropoff: _declaredDropoff ?? _currentArea,
    );
  }

  /// The matrix the detected boundaries select for the current vehicle.
  FareMatrixChoice get _matrixChoice => FareMatrixSelector.choose(
    scope: _serviceArea,
    vehicleId: widget.tripState.selectedVehicle.id,
    reference: _reference,
    driverMode: SurveyModeStore.mode.value.isDriver,
  );

  void _startLiveTracking() {
    // Real-world Kalman-filtered live tracking (ported mad-location-manager
    // pipeline): raw device GPS fixes are smoothed into the breadcrumb
    // trail, distance and instantaneous speed that drive the HUD + puck.
    final LocationTrackingService service = LocationTrackingService.instance;
    _tracking = service;
    service.resetTrip(); // Fresh recording session on every entry.
    _trackingListener = () {
      if (!mounted) return;
      // Only boundary changes reach setState: the timer, distance and speed
      // readouts rebuild inside their own ListenableBuilder, so a GPS fix no
      // longer re-lays out the whole screen.
      if (_resolveServiceAreas()) setState(() {});
    };
    service.addListener(_trackingListener);
    service.retain(); // Refcounted GPS stream (shared with the Fare Map).
  }

  @override
  void dispose() {
    SurveyModeStore.mode.removeListener(_onModeChanged);
    _tracking.removeListener(_trackingListener);
    _tracking.release(); // Never dispose the shared app-wide instance.
    super.dispose();
  }

  String get _formattedTimer {
    final minutes = _tracking.elapsedSeconds ~/ 60;
    final seconds = _tracking.elapsedSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Toggles the recording card between the full telemetry deck and the
  /// minimized live bar so the map can expand edge to edge.
  void _toggleCard({required bool minimize}) {
    Haptics.selection();
    setState(() => _isCardMinimized = minimize);
  }

  /// High-contrast stop confirmation dialog — shared by the full deck's
  /// stop button and the minimized live bar's quick stop action.
  void _showStopTripConfirmation() {
    Haptics.selection();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Complete Trip?', style: AppTypography.headlineSm),
        content: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Text(
            'Finalize this ${widget.tripState.selectedVehicle.name.toLowerCase()} ride at ${_tracking.distanceKm.toStringAsFixed(2)} km and view the official fare receipt?',
            style: AppTypography.bodyMd,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Continue Riding',
              style: TextStyle(color: AppColors.outline),
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _stopTrip();
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.stopRed),
            child: const Text('Finalize Receipt'),
          ),
        ],
      ),
    );
  }

  void _stopTrip() {
    // The shared GPS pipeline keeps running underneath (the Fare Map may
    // still be observing it); this screen's recording session ends here and
    // the snapshot below becomes the official trip record.
    Haptics.success();

    // Neither end of the ride may be priced outside what the vehicle is
    // licensed to serve: a tricycle only inside the 31 Cabadbaran barangays,
    // the five road classes only inside Agusan del Norte.
    final TripServiceArea scope = _serviceArea;
    if (_locatorReady && _hasFix && !scope.canPrice) {
      _showOutsideServiceArea(scope);
      return;
    }

    final TripRecord newTrip = _buildTripRecord();

    // The trip is intentionally NOT written to history here — only the
    // official receipt's explicit "Save to trip history" action persists it.
    Navigator.pushReplacement(
      context,
      LiquidPageRoute(
        builder: (_) =>
            FareResultScreen(tripState: widget.tripState, tripRecord: newTrip),
      ),
    );
  }

  /// The record both the receipt and the analysis read from.
  TripRecord _buildTripRecord() {
    final fareRange = widget.tripState.calculateFareRange(_tracking.distanceKm);

    // The detected boundaries pick the governing matrix. When it carries an
    // exact printed row for this pair, the receipt shows that row instead of
    // the distance estimate.
    final FareMatrixChoice matrix = _matrixChoice;
    final double? printed = matrix.amountFor(
      forDiscounted: widget.tripState.isDiscounted,
    );
    // The ordinance prints a per-passenger fare, and a printed row is charged
    // for every head on board: total = printed fare x passengers. The range
    // fallback already carries the passenger count, so only the printed branch
    // multiplies here.
    final int heads = widget.tripState.passengerCount < 1
        ? 1
        : widget.tripState.passengerCount;
    final double? printedTotal = printed == null ? null : printed * heads;
    final double minFare = printedTotal ?? fareRange['min']!;
    final double maxFare = printedTotal ?? fareRange['max']!;

    final newTrip = TripRecord(
      id: 'trip-${DateTime.now().millisecondsSinceEpoch}',
      vehicle: widget.tripState.selectedVehicle,
      // Detected boundaries name the ride: barangay level for the tricycle,
      // city/municipality for the road classes. The seeded demo route is only
      // a fallback for when the boundary pack or a GPS fix is unavailable.
      origin: _recordedLabel(
        _pickupArea,
        widget.tripState.cityProfile.demoRoute.originName,
      ),
      destination: _recordedLabel(
        _declaredDropoff ?? _currentArea,
        widget.tripState.cityProfile.demoRoute.destinationName,
      ),
      distanceKm: double.parse(_tracking.distanceKm.toStringAsFixed(2)),
      durationSeconds: _tracking.elapsedSeconds,
      passengerCount: widget.tripState.passengerCount,
      isPakyaw: false,
      isDiscounted: widget.tripState.isDiscounted,
      minCalculatedFare: minFare,
      maxCalculatedFare: maxFare,
      timestamp: DateTime.now(),
      city: widget.tripState.selectedCity,
      fareBasis: matrix.isDerived
          ? '${matrix.label} · ${FareMatrixSelector.ordinanceLabel}'
          : matrix.label,
      // The printed rows behind the amount, so the receipt can restate its
      // provenance and the overcharge check can rebuild it from the table.
      fareRows: matrix.hasPrintedFare
          ? List<int>.unmodifiable(matrix.basisRows)
          : const <int>[],
      isComposed: matrix.isDerived,
      // Persist the actual GPS corridor so Trip History replays the real
      // recorded route instead of a stylized placeholder.
      routePoints: _compactRoutePoints(_tracking.trail),
    );

    return newTrip;
  }

  /// The place name stored on the receipt. A rider-chosen matrix label is
  /// marked, so the amount is never presented as GPS-derived when it is not.
  String _recordedLabel(ServiceArea? area, String fallback) {
    if (area == null) return fallback;
    return area.isDeclared ? '${area.label} (chosen)' : area.label;
  }

  /// Explains why no fare can be quoted for a ride that started or ended
  /// outside the vehicle's licensed area, and keeps the recording running.
  void _showOutsideServiceArea(TripServiceArea scope) {
    Haptics.selection();
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: <Widget>[
            const Icon(
              Icons.wrong_location_outlined,
              color: AppColors.tertiaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Outside service area',
                style: AppTypography.headlineSm,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Text(
            '${scope.blockReason ?? 'This trip cannot be priced.'}\n\n'
            'A fare is only quoted when both ends sit inside the area the '
            '${scope.vehicleLabel.toLowerCase()} is licensed to serve.',
            style: AppTypography.bodyMd,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Continue Riding',
              style: TextStyle(color: AppColors.outline),
            ),
          ),
        ],
      ),
    );
  }

  /// Pickup and live-position boundary readout. Tricycles resolve to the
  /// barangay, the five road classes to the city/municipality.
  ///
  /// When the GPS only located one end to its barangay but the ordinance
  /// prints several places there, that row gets a Choose/Change action. The
  /// choice is priced by the same identity matcher as a GPS-resolved place.
  Widget _serviceAreaPanel(VehicleInfo vehicle) {
    final bool barangay =
        ServiceAreaLocator.levelForVehicle(vehicle.id) ==
        ServiceAreaLevel.barangay;
    final TripServiceArea scope = _serviceArea;

    final String levelLabel = barangay ? 'Barangay' : 'City / municipality';
    final String outside = barangay
        ? 'Outside Cabadbaran City'
        : 'Outside Agusan del Norte';
    final bool waitingForFix = _locatorLoaded && !_hasFix;
    final bool pickupChosen = _pickupArea?.isDeclared ?? false;
    final bool dropoffChosen = _declaredDropoff?.isDeclared ?? false;
    final String pickupText = !_locatorLoaded
        ? 'Locating boundary…'
        : waitingForFix
        ? 'Waiting for GPS fix…'
        : '${_pickupArea?.label ?? outside}${pickupChosen ? ' · chosen' : ''}';
    final String liveText = !_locatorLoaded
        ? 'Locating boundary…'
        : waitingForFix
        ? 'Waiting for GPS fix…'
        : _currentArea?.label ?? outside;
    final String dropoffText = _declaredDropoff == null
        ? liveText
        : '${_declaredDropoff!.label} · chosen';
    final bool blocked = _locatorReady && _hasFix && !scope.canPrice;
    final Color accent = blocked ? AppColors.tertiaryFixed : Colors.white;
    final Color muted = blocked ? AppColors.tertiaryFixed : Colors.white60;
    final FareMatrixChoice matrix = _matrixChoice;
    final double? printed = matrix.hasPrintedFare
        ? matrix.amountFor(forDiscounted: widget.tripState.isDiscounted)
        : null;
    final String matrixText = printed == null
        ? matrix.label
        : '₱${printed.toStringAsFixed(2)} · ${matrix.label}';

    final List<FarePlaceOption> pickupOptions = _placeOptions(FareEnd.pickup);
    final List<FarePlaceOption> dropoffOptions = _placeOptions(FareEnd.dropoff);
    final bool pickupPicker =
        _locatorReady &&
        _hasFix &&
        !blocked &&
        pickupOptions.isNotEmpty &&
        (pickupChosen || _multipleFares(pickupOptions));
    final bool dropoffPicker =
        _locatorReady &&
        _hasFix &&
        !blocked &&
        dropoffOptions.isNotEmpty &&
        (dropoffChosen || _multipleFares(dropoffOptions));
    final bool showMatrixNote =
        !blocked &&
        vehicle.id == 'tricycle' &&
        matrix.kind == FareMatrixKind.cityOrdinance &&
        matrix.note.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: blocked
            ? AppColors.tertiaryContainer.withAlpha(60)
            : Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: blocked
            ? Border.all(color: AppColors.tertiaryFixed.withAlpha(140))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.grid_on_rounded, size: 12, color: muted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  levelLabel.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _serviceAreaRow(
            icon: Icons.trip_origin,
            label: 'PICKUP',
            value: pickupText,
            color: accent,
            muted: muted,
            trailing: pickupPicker
                ? _placeAction(
                    pickupChosen ? 'Change' : 'Choose',
                    () => _choosePlace(FareEnd.pickup, pickupOptions),
                  )
                : null,
          ),
          const SizedBox(height: 4),
          _serviceAreaRow(
            icon: blocked ? Icons.wrong_location_outlined : Icons.my_location,
            label: 'NOW AT',
            value: liveText,
            color: accent,
            muted: muted,
            trailing: !dropoffChosen && dropoffPicker
                ? _placeAction(
                    'Choose',
                    () => _choosePlace(FareEnd.dropoff, dropoffOptions),
                  )
                : null,
          ),
          if (dropoffChosen) ...<Widget>[
            const SizedBox(height: 4),
            _serviceAreaRow(
              icon: Icons.flag_outlined,
              label: 'DROPOFF',
              value: dropoffText,
              color: accent,
              muted: muted,
              trailing: dropoffPicker
                  ? _placeAction(
                      'Change',
                      () => _choosePlace(FareEnd.dropoff, dropoffOptions),
                    )
                  : null,
            ),
          ],
          if (!blocked) ...<Widget>[
            const SizedBox(height: 4),
            _serviceAreaRow(
              icon: Icons.receipt_long_outlined,
              label: matrix.isDerived ? matrix.label.toUpperCase() : 'MATRIX',
              value: matrixText,
              color: accent,
              muted: muted,
            ),
            if (showMatrixNote)
              Padding(
                padding: const EdgeInsets.only(left: 76, top: 2, right: 4),
                child: Text(
                  matrix.note,
                  style: TextStyle(fontSize: 10.5, height: 1.3, color: muted),
                ),
              ),
          ],
          if (dropoffPicker || pickupPicker) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'The GPS located a trip end only to its barangay. Choose the '
              'printed place to quote its own row.',
              style: TextStyle(fontSize: 10.5, height: 1.3, color: muted),
            ),
          ],
          if (blocked) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Fares are blocked: this ${vehicle.name.toLowerCase()} cannot be '
              'priced outside its licensed area.',
              style: const TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: AppColors.tertiaryFixed,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Printed-place options for one end of the ride, tricycle only.
  List<FarePlaceOption> _placeOptions(FareEnd end) {
    if (widget.tripState.selectedVehicle.id != 'tricycle') {
      return const <FarePlaceOption>[];
    }
    return FareMatrixSelector.optionsFor(
      scope: _serviceArea,
      end: end,
      reference: _reference,
    );
  }

  /// True when the options print more than one amount, which is exactly when
  /// the quote cannot settle on a row by itself.
  static bool _multipleFares(List<FarePlaceOption> options) =>
      options.map((FarePlaceOption option) => option.regular).toSet().length >
      1;

  Widget _placeAction(String text, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white.withAlpha(26),
          minimumSize: const Size(0, 26),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              text,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.expand_more, size: 14),
          ],
        ),
      ),
    );
  }

  /// Opens the printed-place sheet and applies the rider's choice to that end
  /// of the ride. Choosing the bare barangay is a real choice too: it quotes
  /// the row printed for the barangay itself (Bay-ang's ₱20 row).
  Future<void> _choosePlace(FareEnd end, List<FarePlaceOption> options) async {
    final ServiceArea? detected = end == FareEnd.pickup
        ? _pickupArea
        : _currentArea;
    if (detected == null || options.isEmpty) return;
    Haptics.selection();
    final PrintedPlacePickerResult? result =
        await showModalBottomSheet<PrintedPlacePickerResult>(
          context: context,
          backgroundColor: AppColors.surfaceContainerLowest,
          showDragHandle: true,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          builder: (BuildContext sheet) => PrintedPlacePicker(
            title: end == FareEnd.pickup
                ? 'Choose your pickup'
                : 'Choose your drop-off',
            barangay: detected.name,
            options: options,
            selectedPlaceId: end == FareEnd.pickup
                ? _pickupArea?.declaredPlaceId
                : _declaredDropoff?.declaredPlaceId,
          ),
        );
    if (result == null || !mounted) return;
    Haptics.tap();
    final FarePlaceOption? chosen = result.option;
    setState(() {
      if (end == FareEnd.pickup) {
        final ServiceArea? base = _pickupArea;
        if (base != null) {
          _pickupArea = base.withDeclaredPlace(
            chosen?.placeId,
            label: chosen?.label,
          );
        }
      } else if (chosen == null) {
        _declaredDropoff = null;
      } else {
        final ServiceArea base = _currentArea ?? _declaredDropoff!;
        _declaredDropoff = base.withDeclaredPlace(
          chosen.placeId,
          label: chosen.label,
        );
      }
    });
  }

  Widget _serviceAreaRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color muted,
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 14, color: muted),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 56,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: muted,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  /// Downsamples the full Kalman breadcrumb into a lightweight polyline
  /// (≤ ~160 samples, endpoints always preserved) so the recorded GPS
  /// corridor persists compactly inside the [TripRecord] for replay.
  List<RoutePoint> _compactRoutePoints(List<LocationPoint> trail) {
    if (trail.isEmpty) {
      return const <RoutePoint>[];
    }
    const int maxSamples = 160;
    if (trail.length <= maxSamples) {
      return trail
          .map(
            (LocationPoint p) =>
                RoutePoint(p.lat, p.lng, recordedAtMs: p.timestampMs),
          )
          .toList(growable: false);
    }
    final int stride = (trail.length / maxSamples).ceil();
    final List<RoutePoint> points = <RoutePoint>[];
    for (int i = 0; i < trail.length; i += stride) {
      points.add(
        RoutePoint(
          trail[i].lat,
          trail[i].lng,
          recordedAtMs: trail[i].timestampMs,
        ),
      );
    }
    final LocationPoint tail = trail.last;
    final RoutePoint last = RoutePoint(
      tail.lat,
      tail.lng,
      recordedAtMs: tail.timestampMs,
    );
    if (points.last.lat != last.lat || points.last.lng != last.lng) {
      points.add(last);
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = widget.tripState.selectedVehicle;

    return Scaffold(
      backgroundColor: AppColors.surface,
      // True edge-to-edge: the scaffold surface and translucent glass app bar
      // bleed to the physical top of the screen; the body SafeArea keeps the
      // recording HUD clear of the bar zones revealed on edge swipes.
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        title: 'Live Trip Recording',
        showBackButton: true,
        onBack: () => Navigator.pop(context),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Column(
              children: [
                // ── Live Map Viewport ────────────────────────────────────
                // Expanded so the Kalman-tracked map grows to fill every
                // pixel freed when the recording card is minimized below.
                Expanded(
                  // The snap-to-puck toggle is fixed at the bottom-right
                  // corner; the map's own four-pill control set glides up
                  // out of its zone (see MapCanvasWidget's adaptive
                  // control cluster) so the two can never cover each other.
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The map is the only widget that needs every fix, so it
                      // owns a scoped listener instead of the whole screen.
                      ListenableBuilder(
                        listenable: _tracking,
                        builder: (BuildContext context, _) {
                          final Map<String, double> fareRange = widget.tripState
                              .calculateFareRange(_tracking.distanceKm);
                          return MapCanvasWidget(
                            isLiveRecording: true,
                            originName: widget
                                .tripState
                                .cityProfile
                                .demoRoute
                                .originName,
                            destinationName: widget
                                .tripState
                                .cityProfile
                                .demoRoute
                                .destinationName,
                            distanceText:
                                '${_tracking.distanceKm.toStringAsFixed(2)} km',
                            fareEstimateText:
                                '₱${fareRange['min']!.toStringAsFixed(0)} – ₱${fareRange['max']!.toStringAsFixed(0)}',
                            trail: _tracking.trail,
                            currentLocation: _tracking.currentPoint,
                            followPuck: _followPuck,
                          );
                        },
                      ),
                      // Snap to Puck / Free Pan floating glass toggle.
                      Positioned(
                        bottom: 14,
                        right: 14,
                        child: _SnapPuckToggle(
                          following: _followPuck,
                          onToggle: () {
                            Haptics.selection();
                            setState(() {
                              _followPuck = !_followPuck;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                // ── Collapsible Recording Card ────────────────────────────
                // Cross-fades between the full telemetry deck and a slim
                // live bar so the map can be viewed expanded, full-bleed.
                ListenableBuilder(
                  listenable: _tracking,
                  builder: (BuildContext context, _) {
                    final Map<String, double> fareRange = widget.tripState
                        .calculateFareRange(_tracking.distanceKm);
                    return AnimatedCrossFade(
                      duration: const Duration(milliseconds: 420),
                      sizeCurve: Curves.easeOutCubic,
                      crossFadeState: _isCardMinimized
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: ConstrainedBox(
                        constraints: BoxConstraints(
                          // Deck cap tuned so the live map keeps at least 45%
                          // of the body — enough height for the four control
                          // pills to hold symmetric clearance from both the
                          // header and the snap-to-puck toggle while recording.
                          maxHeight: (constraints.maxHeight * 0.55).clamp(
                            220.0,
                            10000.0,
                          ),
                        ),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            children: [
                              // Live Trip Analytics Overlay Deck — the full telemetry HUD.
                              // Minimize it via the collapse chevron to expand the map edge
                              // to edge.
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  0,
                                ),
                                child: Column(
                                  children: [
                                    // Deep Navy Glass Data Hub Card
                                    EntranceAnimation(
                                      delay: const Duration(milliseconds: 60),
                                      child: LiquidGlassContainer(
                                        tint: AppColors.inverseSurface,
                                        tintOpacity: 0.96,
                                        borderRadius: BorderRadius.circular(22),
                                        padding: const EdgeInsets.all(18),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x33000000),
                                            blurRadius: 18,
                                            offset: Offset(0, 6),
                                          ),
                                        ],
                                        child: Column(
                                          children: [
                                            // Top Row: Status & Audio Cue
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 4,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withAlpha(25),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            999,
                                                          ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Container(
                                                          width: 8,
                                                          height: 8,
                                                          decoration:
                                                              const BoxDecoration(
                                                                color: AppColors
                                                                    .error,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        const Flexible(
                                                          child: Text(
                                                            'RECORDING TRIP',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: AppColors
                                                                  .inverseOnSurface,
                                                              letterSpacing:
                                                                  0.8,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: [
                                                      const Icon(
                                                        Icons.volume_up,
                                                        size: 16,
                                                        color: Colors.white70,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Flexible(
                                                        child: Text(
                                                          SurveyModeStore
                                                                  .mode
                                                                  .value
                                                                  .isDriver
                                                              ? 'Matrix mode'
                                                              : 'Ordinance mode',
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 12,
                                                                color: Colors
                                                                    .white70,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                // Collapse the card so the live map expands
                                                // edge to edge (restore from the mini bar).
                                                _DeckCollapseButton(
                                                  onTap: () => _toggleCard(
                                                    minimize: true,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 14),

                                            // Hero Readout: Big Bold Elapsed Time with RollingNumberText
                                            const Text(
                                              'ELAPSED RIDE TIME',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white60,
                                                letterSpacing: 1.0,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: RollingNumberText(
                                                value: _formattedTimer,
                                                style: const TextStyle(
                                                  fontSize: 52,
                                                  fontWeight: FontWeight.w900,
                                                  color: Colors.white,
                                                  letterSpacing: 1.5,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 16),

                                            // 3 Real-time telemetry badges
                                            Row(
                                              children: [
                                                // Distance Chip
                                                Expanded(
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 10,
                                                          horizontal: 8,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withAlpha(20),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            14,
                                                          ),
                                                    ),
                                                    child: Column(
                                                      children: [
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: const [
                                                            Icon(
                                                              Icons.route,
                                                              size: 14,
                                                              color: Colors
                                                                  .white70,
                                                            ),
                                                            SizedBox(width: 4),
                                                            Flexible(
                                                              child: Text(
                                                                'Distance',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  color: Colors
                                                                      .white70,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              RollingNumberText(
                                                                value: _tracking
                                                                    .distanceKm
                                                                    .toStringAsFixed(
                                                                      2,
                                                                    ),
                                                                style: const TextStyle(
                                                                  fontSize: 18,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                              ),
                                                              const Text(
                                                                ' km',
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  color: Colors
                                                                      .white70,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),

                                                // Vehicle Type Chip
                                                Expanded(
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 10,
                                                          horizontal: 8,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withAlpha(20),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            14,
                                                          ),
                                                    ),
                                                    child: Column(
                                                      children: [
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            Icon(
                                                              vehicle.icon,
                                                              size: 14,
                                                              color: Colors
                                                                  .white70,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            const Flexible(
                                                              child: Text(
                                                                'Mode',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  color: Colors
                                                                      .white70,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Text(
                                                          vehicle.name,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 15,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),

                                                // Live Speed Chip
                                                Expanded(
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 10,
                                                          horizontal: 8,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withAlpha(20),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            14,
                                                          ),
                                                    ),
                                                    child: Column(
                                                      children: [
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: const [
                                                            Icon(
                                                              Icons.speed,
                                                              size: 14,
                                                              color: Colors
                                                                  .white70,
                                                            ),
                                                            SizedBox(width: 4),
                                                            Flexible(
                                                              child: Text(
                                                                'Speed',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  color: Colors
                                                                      .white70,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              RollingNumberText(
                                                                value: _tracking
                                                                    .speedKmh
                                                                    .toStringAsFixed(
                                                                      0,
                                                                    ),
                                                                style: const TextStyle(
                                                                  fontSize: 18,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                              ),
                                                              const Text(
                                                                ' km/h',
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  color: Colors
                                                                      .white70,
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
                                            const SizedBox(height: 12),

                                            // Mini Live Fare Estimate Preview Pill
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors
                                                    .primaryContainer
                                                    .withAlpha(150),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 24,
                                                    height: 24,
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: AppColors
                                                              .secondaryFixed,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    child: const Center(
                                                      child: Text(
                                                        '₱',
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 13,
                                                          color: AppColors
                                                              .onSecondaryFixed,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        const Text(
                                                          'Calculated legal rate',
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            color:
                                                                Colors.white70,
                                                          ),
                                                        ),
                                                        Text(
                                                          'Est. bracket: ₱${fareRange['min']!.toStringAsFixed(0)} - ₱${fareRange['max']!.toStringAsFixed(0)} so far',
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 14,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const Icon(
                                                    Icons.verified,
                                                    color: AppColors
                                                        .secondaryFixed,
                                                    size: 20,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 10),

                                            // Detected boundaries: pickup + live
                                            // position, resolved at the level this
                                            // vehicle is priced at.
                                            _serviceAreaPanel(vehicle),

                                            const SizedBox(height: 10),

                                            // Route Context Footnote
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        Icons.gavel,
                                                        size: 13,
                                                        color: Colors.white60,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Flexible(
                                                        child: Text(
                                                          vehicle
                                                              .regulationMatrix,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 11,
                                                                color: Colors
                                                                    .white60,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Text(
                                                    'Base: ₱${vehicle.baseFare.toStringAsFixed(0)} (1st km)',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    textAlign: TextAlign.right,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.white60,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Street Alert & Verification Banner
                                    EntranceAnimation(
                                      delay: const Duration(milliseconds: 120),
                                      child: Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: const [
                                            Icon(
                                              Icons.lightbulb_outline,
                                              size: 20,
                                              color:
                                                  AppColors.tertiaryContainer,
                                            ),
                                            SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'No extra bag surge authorized',
                                                    style:
                                                        AppTypography.labelMd,
                                                  ),
                                                  SizedBox(height: 2),
                                                  Text(
                                                    'Standard backpack and grocery payloads do not incur surcharges under local trike guidelines.',
                                                    style: AppTypography.bodyMd,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 18),

                                    // Stop Trip Action Button (LiquidPressButton with Red glow)
                                    EntranceAnimation(
                                      delay: const Duration(milliseconds: 180),
                                      child: LiquidPressButton(
                                        backgroundColor: AppColors.stopRed,
                                        foregroundColor: Colors.white,
                                        glowColor: AppColors.stopRed,
                                        height: 54,
                                        borderRadius: 18,
                                        onPressed: _showStopTripConfirmation,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: const [
                                              Icon(Icons.stop, size: 22),
                                              SizedBox(width: 8),
                                              Text(
                                                'Stop trip',
                                                style: AppTypography.labelLg,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    // Safety Dispute Link
                                    EntranceAnimation(
                                      delay: const Duration(milliseconds: 240),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.report_problem_outlined,
                                            size: 15,
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: TextButton(
                                              onPressed: () {
                                                Haptics.tap();
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Cabadbaran BPLO / CSTMTF',
                                                        ),
                                                      ),
                                                    );
                                              },
                                              child: const Text(
                                                'Overcharging dispute or driver issue?',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.labelSm,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      secondChild: _MinimizedRecordingBar(
                        timerText: _formattedTimer,
                        distanceKm: _tracking.distanceKm,
                        onRestore: () => _toggleCard(minimize: false),
                        onStop: _showStopTripConfirmation,
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SnapPuckToggle extends StatelessWidget {
  final bool following;
  final VoidCallback onToggle;

  const _SnapPuckToggle({required this.following, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: following ? 'Camera following puck' : 'Free map exploration',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        child: LiquidGlassContainer(
          tint: following ? AppColors.primary : AppColors.inverseSurface,
          tintOpacity: 0.92,
          blurSigma: 12,
          borderRadius: BorderRadius.circular(999),
          borderColor: Colors.white.withValues(alpha: 0.35),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                following ? Icons.my_location : Icons.open_with,
                size: 15,
                color: following
                    ? AppColors.onPrimary
                    : AppColors.inverseOnSurface,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  following ? 'Following puck' : 'Free pan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: following
                        ? AppColors.onPrimary
                        : AppColors.inverseOnSurface,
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

/// Small circular dark-glass chevron that minimizes the recording card so
/// the live map can expand edge to edge.
class _DeckCollapseButton extends StatelessWidget {
  final VoidCallback onTap;

  const _DeckCollapseButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Minimize trip card to expand the map',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(25),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 0.8,
            ),
          ),
          child: const Icon(
            Icons.keyboard_arrow_down,
            size: 20,
            color: Colors.white70,
          ),
        ),
      ),
    );
  }
}

/// Slim live bar shown while the recording card is minimized: keeps the
/// elapsed timer, the exact recorded distance and quick actions floating
/// so the map stays expanded edge to edge.
class _MinimizedRecordingBar extends StatelessWidget {
  final String timerText;
  final double distanceKm;
  final VoidCallback onRestore;
  final VoidCallback onStop;

  const _MinimizedRecordingBar({
    required this.timerText,
    required this.distanceKm,
    required this.onRestore,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: LiquidGlassContainer(
        tint: AppColors.inverseSurface,
        tintOpacity: 0.96,
        borderRadius: BorderRadius.circular(18),
        borderColor: Colors.white.withValues(alpha: 0.30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.circle, size: 9, color: AppColors.stopRed),
            const SizedBox(width: 8),
            RollingNumberText(
              value: timerText,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RollingNumberText(
                      value: distanceKm.toStringAsFixed(2),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const Text(
                      ' km',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            _MinimizedBarAction(
              tooltip: 'Stop trip',
              icon: Icons.stop_rounded,
              foreground: AppColors.stopRed,
              onTap: onStop,
            ),
            const SizedBox(width: 8),
            _MinimizedBarAction(
              tooltip: 'Show trip card',
              icon: Icons.keyboard_arrow_up,
              foreground: Colors.white,
              onTap: onRestore,
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular glass action button used inside the minimized recording bar.
class _MinimizedBarAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color foreground;
  final VoidCallback onTap;

  const _MinimizedBarAction({
    required this.tooltip,
    required this.icon,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(30),
            shape: BoxShape.circle,
            border: Border.all(
              color: foreground.withValues(alpha: 0.45),
              width: 0.8,
            ),
          ),
          child: Icon(icon, size: 18, color: foreground),
        ),
      ),
    );
  }
}
