import 'dart:async' show unawaited;
import 'dart:convert' show jsonDecode;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;

import '../services/boundary_overlay_repository.dart';
import '../services/location_tracking_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../utils/style_layer_order.dart';
import 'liquid_glass.dart';
import 'rolling_number_text.dart';

/// Immersive stylized Mindanao vector map with a liquid glass HUD: floating
/// frosted control pills (re-center, layer switcher, zoom), a GPS status
/// pill, rolling distance / fare telemetry and a custom-painted canvas with
/// radar ripples, a glowing route pulse comet, marching dashes and distinct
/// origin / destination pin badges.
class MapCanvasWidget extends StatefulWidget {
  /// Canvas height. Pass `null` to fill all available space (full-bleed).
  final double? height;

  final bool isLiveRecording;
  final String originName;
  final String destinationName;
  final String distanceText;

  /// Optional customary fare corridor rendered on the rolling telemetry pill.
  final String? fareEstimateText;

  /// Vertical inset of the floating HUD overlays so they clear a floating
  /// glass header deck rendered above the canvas.
  final double statusTopOffset;

  /// Whether the bottom origin / destination route callout card is shown.
  final bool showRouteCallout;

  /// Kalman-smoothed breadcrumb trail (live recording) or replay route
  /// (history modal). When provided, the canvas renders the actual trail,
  /// milestone pins and — for live trips — the animated tracking puck.
  final List<LocationPoint>? trail;

  /// Whether the floating glass HUD (GPS pill, bearing chip, control pills
  /// and route callout) is shown. Route replay sheets pass `false` for a
  /// pure map presentation.
  final bool showHudOverlays;

  /// Whether the live map camera continuously eases to the latest trail
  /// point ("Snap to Puck") on devices running the Mapbox basemap.
  final bool followPuck;

  /// Latest Kalman-smoothed user location (real GPS). Drives the location
  /// puck and camera re-centering even without a breadcrumb trail — e.g.
  /// the Fare Map home window.
  final LocationPoint? currentLocation;

  /// Whether the tracking puck is rendered at [currentLocation].
  final bool showLocationPuck;

  /// Optional external transformation controller for the fallback vector
  /// map (used by replay sheets for programmatic zoom/fit).
  final TransformationController? transformationController;

  /// Whether the camera automatically fits the full trail bounding box
  /// (history replay sheets) so the complete recorded route from pickup
  /// Point A to drop-off Point B is framed with margin padding.
  final bool fitToBounds;

  /// Whether the compact floating zoom corridor (+ / − glass pills) is
  /// rendered even when the full HUD overlay stack is hidden.
  final bool showZoomControls;

  /// Whether the LGU / barangay boundary pack is drawn over the basemap.
  /// Saved-trip replays switch it off so the recorded distance line is the
  /// only overlay, which also avoids tessellating two province-wide fills
  /// for a 300 px thumbnail.
  final bool showBoundaries;

  /// Active-city centro suffix rendered in the GPS status pill.
  final String centroLabel;

  /// Geographic anchor the fallback vector map projects the live puck
  /// against (the active city's center).
  final double anchorLat;
  final double anchorLng;

  const MapCanvasWidget({
    super.key,
    this.height,
    this.isLiveRecording = false,
    this.originName = 'Cabadbaran City Hall',
    this.destinationName = 'Cabadbaran Public Market',
    this.distanceText = 'Est. ~2.4 km',
    this.fareEstimateText,
    this.statusTopOffset = 14,
    this.showRouteCallout = true,
    this.trail,
    this.showHudOverlays = true,
    this.followPuck = false,
    this.currentLocation,
    this.showLocationPuck = true,
    this.transformationController,
    this.fitToBounds = false,
    this.showZoomControls = false,
    this.showBoundaries = true,
    this.centroLabel = 'Cabadbaran Centro',
    this.anchorLat = 9.1157,
    this.anchorLng = 125.5427,
  });

  @override
  State<MapCanvasWidget> createState() => _MapCanvasWidgetState();
}

class _MapCanvasWidgetState extends State<MapCanvasWidget>
    with TickerProviderStateMixin {
  late final AnimationController _animController;
  late final AnimationController _puckInterpolationController;
  late final TransformationController _transformController;
  bool _isTerrainMode = false;

  /// Whether this map's route is the top-most one (see [_routeVisible]).
  bool _wasRouteVisible = true;

  /// Whether the LGU / barangay boundary polygons are drawn on the basemap.
  /// They are on by default: the app's whole scope is one province, so the
  /// administrative outline is part of the map's meaning, not decoration.
  bool _boundariesVisible = true;

  /// Style generation counter: every style load (including the terrain
  /// toggle's style swap) destroys custom sources, so the boundary layers are
  /// rebuilt once per generation. Starts at 1 so the very first pass can never
  /// be mistaken for one that already ran.
  int _styleGeneration = 1;
  int? _boundaryAttachedGeneration;
  bool _boundaryAttachInFlight = false;
  bool _boundaryAttachQueued = false;
  int _boundaryAttempt = 0;
  static const int _boundaryMaxAttempts = 12;
  static const Duration _boundaryRetryDelay = Duration(milliseconds: 500);

  // Style ids — stable so visibility can be toggled without re-adding.
  static const String _lguSourceId = 'farefair-adn-lgu-source';
  static const String _lguCasingLayerId = 'farefair-adn-lgu-casing';
  static const String _lguFillLayerId = 'farefair-adn-lgu-fill';
  static const String _lguLineLayerId = 'farefair-adn-lgu-line';
  static const String _barangaySourceId = 'farefair-cabadbaran-barangay-source';
  static const String _barangayFillLayerId =
      'farefair-cabadbaran-barangay-fill';
  static const String _barangayLineLayerId =
      'farefair-cabadbaran-barangay-line';
  static const List<String> _boundaryLayerIds = <String>[
    _lguCasingLayerId,
    _lguFillLayerId,
    _lguLineLayerId,
    _barangayFillLayerId,
    _barangayLineLayerId,
  ];

  /// Live Mapbox controller driving the native basemap on real devices.
  MapboxMap? _mapboxMap;

  /// The native `MapWidget`, minted once. Rebuilding it on every GPS fix made
  /// the plugin re-publish its event subscriptions to the platform on each
  /// tick, so the same instance is reused for the life of the screen.
  Widget? _nativeMapWidget;

  /// Mapbox annotation managers mirroring the breadcrumb trail + puck on
  /// the live basemap (device-only path).
  PolylineAnnotationManager? _trailLineManager;
  CircleAnnotationManager? _trailPuckManager;
  PolylineAnnotation? _trailLineAnnotation;

  /// The short live segment between the newest breadcrumb the line has drawn
  /// and the puck's interpolated position. It is redrawn with the puck, so the
  /// visible line ends exactly where the dot is instead of running ahead of it
  /// for the whole glide window.
  PolylineAnnotation? _glideLineAnnotation;
  LocationPoint? _glideFromPoint;
  bool _mapboxTrailSyncing = false;

  /// Whether the camera has already eased to the user's first acquired fix
  /// (so the map opens centered where the user actually is).
  bool _centeredOnUserOnce = false;

  /// The created native puck pair (accuracy aura + solid dot). Kept alive so
  /// per-frame glide updates ride the cheap `update` channel instead of
  /// delete/create cycles on every GPS fix (device-only path).
  CircleAnnotation? _puckAuraAnnotation;
  CircleAnnotation? _puckDotAnnotation;

  /// Timestamp of the last native puck push, throttling glide updates to
  /// ~30 Hz so the annotation channel never floods the platform channel.
  DateTime? _lastPuckNativePush;

  /// Spacing between the last two fixes, smoothed. The glide tween runs for
  /// exactly this long, so the puck moves at a constant speed and arrives as
  /// the next fix lands — instead of sprinting on the ease-out curve and then
  /// standing still until the next one.
  int _fixIntervalMs = 1000;
  DateTime? _lastFixAt;

  /// Length of the trail last mirrored onto the native polyline layer.
  int _lastSyncedTrailLength = 0;

  /// Whether the one-shot bounding-box camera fit (history replays) has
  /// already been applied for this map instance.
  bool _boundsFitApplied = false;

  /// Puck glide interpolation state: the puck renders at
  /// [_interpolatedPuckPoint], tweened from [_previousPuckPoint] toward
  /// [_targetPuckPoint] over the measured fix interval, so consecutive GPS
  /// fixes melt into one constant-speed glide instead of teleport hops.
  LocationPoint? _previousPuckPoint;
  LocationPoint? _targetPuckPoint;
  LocationPoint? _interpolatedPuckPoint;

  /// The newest RAW fix (pre-interpolation) — the camera glide destination.
  LocationPoint? get _rawPuckPoint {
    final LocationPoint? current = widget.currentLocation;
    if (current != null && current.lat.isFinite && current.lng.isFinite) {
      return current;
    }
    final List<LocationPoint>? trail = widget.trail;
    if (trail != null && trail.isNotEmpty) {
      final LocationPoint last = trail.last;
      if (last.lat.isFinite && last.lng.isFinite) {
        return last;
      }
    }
    return null;
  }

  /// The point the location puck and HUD render at RIGHT NOW: the
  /// frame-by-frame interpolated glide position while a tween is active,
  /// falling back to the raw fix otherwise. Always finite — never NaN
  /// reaches the painter or the native map.
  LocationPoint? get _effectivePuckPoint {
    final LocationPoint? interpolated = _interpolatedPuckPoint;
    if (interpolated != null &&
        interpolated.lat.isFinite &&
        interpolated.lng.isFinite) {
      return interpolated;
    }
    return _rawPuckPoint;
  }

  /// The trail the fallback painter draws: the recorded breadcrumbs with the
  /// final vertex moved onto the puck's interpolated position. Without this
  /// the line runs to the newest raw fix while the dot is still gliding
  /// toward it — the same ahead-of-the-puck look the native glide segment
  /// fixes.
  ///
  /// The backing list is cached and only its last element changes per frame,
  /// so a 1,200-point trail costs no allocation during the pulse animation.
  List<LocationPoint> _paintedTrail() {
    final List<LocationPoint> trail = widget.trail ?? const <LocationPoint>[];
    final LocationPoint? puck = widget.showLocationPuck
        ? _effectivePuckPoint
        : null;
    if (puck == null || trail.length < 2) return trail;
    if (_paintedTrailCache == null || _paintedTrailLength != trail.length) {
      _paintedTrailCache = <LocationPoint>[...trail];
      _paintedTrailLength = trail.length;
    }
    _paintedTrailCache![trail.length - 1] = puck;
    return _paintedTrailCache!;
  }

  List<LocationPoint>? _paintedTrailCache;
  int _paintedTrailLength = 0;

  @override
  void initState() {
    super.initState();
    _transformController =
        widget.transformationController ?? TransformationController();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    // The pulse ticker only drives the custom-painted fallback basemap. On a
    // device the native Mapbox view replaces it, so leaving the controller
    // repeating would keep waking the engine every vsync for the whole app
    // lifetime — stealing frame budget from the platform map for nothing.
    if (!_mapboxRuntimeAvailable) _animController.repeat();

    // Puck glide engine: every freshly acquired Kalman fix starts a tween
    // whose duration matches the measured gap between fixes, and this ticker
    // lerps the rendered position, bearing and accuracy aura per frame. A
    // linear ramp (no ease curve) keeps the speed constant, which is what
    // reads as "gliding" rather than "lurch, crawl, pause".
    _puckInterpolationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..addListener(_onPuckInterpolationTick);
  }

  /// Per-frame puck glide step: moves the interpolated position along the
  /// active tween at constant speed, rotates the bearing across the shortest
  /// compass arc, lerps the speed/accuracy telemetry and pushes the throttled
  /// position into the native Mapbox annotation layer together with the short
  /// glide segment. No setState here — the vector painter already repaints
  /// through the repeating pulse ticker and the native annotations glide
  /// through the manager update channel.
  void _onPuckInterpolationTick() {
    if (!mounted) return;
    final LocationPoint? prev = _previousPuckPoint;
    final LocationPoint? target = _targetPuckPoint;
    if (prev == null || target == null) return;
    final double t = _puckInterpolationController.value;
    _interpolatedPuckPoint = LocationPoint(
      lat: prev.lat + (target.lat - prev.lat) * t,
      lng: prev.lng + (target.lng - prev.lng) * t,
      heading: _lerpHeadingDeg(prev.heading, target.heading, t),
      speedMps: prev.speedMps + (target.speedMps - prev.speedMps) * t,
      accuracy: prev.accuracy + (target.accuracy - prev.accuracy) * t,
      timestampMs: target.timestampMs,
    );
    if (_puckInterpolationController.isCompleted) {
      // Tween finished — pin the exact target so no sub-pixel residue
      // lingers between GPS ticks.
      _interpolatedPuckPoint = target;
    }
    final LocationPoint point = _interpolatedPuckPoint!;
    if (_updateMapboxPuck(point)) _updateMapboxGlideLine(point);
  }

  /// Shortest-arc compass interpolation (0–360° azimuth, clockwise), so a
  /// turn from 350° → 10° sweeps through north instead of spinning -340°.
  double _lerpHeadingDeg(double from, double to, double t) {
    double delta = (to - from) % 360.0;
    if (delta < -180.0) delta += 360.0;
    if (delta > 180.0) delta -= 360.0;
    return (from + delta * t) % 360.0;
  }

  /// Live GPS status pill caption: real accuracy when a fix is acquired,
  /// and the truth when the OS location switch is off.
  String get _gpsStatusText {
    final LocationPoint? location = _effectivePuckPoint;
    if (location != null) {
      return 'GPS Active • ${location.accuracy.toStringAsFixed(0)}m accuracy';
    }
    if (!LocationTrackingService.instance.isRunning) {
      return 'GPS off • turn on location';
    }
    return widget.isLiveRecording
        ? 'GPS tracking active • acquiring fix'
        : 'GPS active • awaiting fix';
  }

  /// Cabadbaran City centre — the default Fare Map camera target in
  /// Agusan del Norte.
  static const double _defaultLng = 125.5427;
  static const double _defaultLat = 9.1157;
  static const double _defaultZoom = 11.5;

  /// The native Mapbox runtime only exists on real devices — `flutter test`
  /// executes on the host VM with no platform views, so the test pipeline
  /// (and web) renders the stylized custom-painted vector basemap instead.
  static bool get _mapboxRuntimeAvailable =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void dispose() {
    _animController.dispose();
    _puckInterpolationController.dispose();
    if (widget.transformationController == null) {
      _transformController.dispose();
    }
    super.dispose();
  }

  void _onMapboxCreated(MapboxMap map) {
    _mapboxMap = map;
    _applyOrnamentSafeInsets(map);
    // Instant lock: open the camera straight onto the user's coordinates
    // when a fix is already acquired (frame 0), downtown Cabadbaran City
    // otherwise — the first sync then eases to live fixes seamlessly.
    final LocationPoint? lock = _rawPuckPoint;
    unawaited(
      map.setCamera(
        CameraOptions(
          center: Point(
            coordinates: Position(
              lock?.lng ?? _defaultLng,
              lock?.lat ?? _defaultLat,
            ),
          ),
          zoom: lock != null ? 15.5 : _defaultZoom,
          bearing: 0,
          pitch: 0,
        ),
      ),
    );
    // Do not rely on the one-shot style-loaded event to place the overlays:
    // kick a pass of our own here, and again once the map is interactive.
    _scheduleBoundaryAttach(const Duration(milliseconds: 400));
    _scheduleBoundaryAttach(const Duration(milliseconds: 1500));
    // Same for the trail/puck annotation managers.
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      unawaited(_attachMapboxTrail());
    });
  }

  /// Built-in Mapbox ornament collision management. The app's frosted glass
  /// HUD owns every map edge — GPS status pill + telemetry chips on the top
  /// band, the spring control column on the top right, the route callout /
  /// estimator deck / recording bar along the bottom — so the built-in
  /// compass and scale bar are disabled outright (their zones are always
  /// covered), while the logo + attribution stay visible, pinned clear
  /// above every bottom container.
  void _applyOrnamentSafeInsets(MapboxMap map) {
    try {
      unawaited(map.compass.updateSettings(CompassSettings(enabled: false)));
      unawaited(map.scaleBar.updateSettings(ScaleBarSettings(enabled: false)));
      // Mapbox watermark (logo + attribution) — legally required on map
      // views, so it stays, hugging the bottom-left corner. Because both
      // are pinned to the map view's own bounds, they automatically ride
      // up — smoothly, every frame — as the live record card expands and
      // the map viewport shrinks, staying snug above the card's border.
      unawaited(
        map.logo.updateSettings(
          LogoSettings(
            position: OrnamentPosition.BOTTOM_LEFT,
            marginBottom: 12, // Snug against the corner.
          ),
        ),
      );
      // Attribution "ⓘ" exclamation button disabled per product decision —
      // the Mapbox logo watermark itself stays pinned at the bottom-left
      // corner. (Re-enable here if your Mapbox account requires the info
      // button.)
      unawaited(
        map.attribution.updateSettings(AttributionSettings(enabled: false)),
      );
    } catch (_) {
      // Ornament APIs vary across mapbox builds — never fatal.
    }
  }

  /// False while another route (the live recorder) covers this map. Flutter
  /// keeps the covered map mounted, so without this gate its platform side
  /// would keep syncing annotations and easing the camera behind the veil —
  /// doubling the per-fix cost of every GPS tick.
  bool get _routeVisible {
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    return route?.isCurrent ?? true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `ModalRoute.isCurrent` flips on push/pop, which is a dependency change:
    // catch up on whatever was skipped while the map was covered.
    final bool visible = _routeVisible;
    if (visible && !_wasRouteVisible) _syncMapboxTrail();
    _wasRouteVisible = visible;
  }

  @override
  void didUpdateWidget(covariant MapCanvasWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.showBoundaries != oldWidget.showBoundaries) {
      // Boundary visibility is baked into which style layers exist, so the
      // next pass has to re-attach (or drop) them for the new setting.
      _boundaryAttachedGeneration = null;
      _boundaryAttempt = 0;
      _scheduleBoundaryAttach(Duration.zero);
    }

    // A map covered by a pushed route (live recording over the Fare Map) must
    // not keep pushing annotations and camera animations the rider cannot
    // see — that silently doubles the work of every GPS fix.
    if (!_routeVisible) return;

    if (widget.trail != oldWidget.trail ||
        widget.currentLocation != oldWidget.currentLocation ||
        widget.followPuck != oldWidget.followPuck ||
        widget.showLocationPuck != oldWidget.showLocationPuck) {
      _syncMapboxTrail();
    }

    // Puck glide: chain a fresh tween from wherever the puck is rendered
    // RIGHT NOW (mid-flight included) toward the newly acquired fix, so
    // consecutive GPS ticks melt into one continuous glide — never a
    // snap, stutter or teleport.
    final LocationPoint? newFix = _rawPuckPoint;
    if (newFix == null) return;

    // Measure the real cadence of the fixes. A receiver that delivers every
    // 1 s but is tweened over 850 ms leaves the puck frozen for the last
    // 150 ms of every second — the "choppy" beat riders notice. Matching the
    // tween to the measured gap removes that pause entirely.
    final DateTime now = DateTime.now();
    final DateTime? previousFixAt = _lastFixAt;
    _lastFixAt = now;
    if (previousFixAt != null) {
      final int gapMs = now.difference(previousFixAt).inMilliseconds;
      if (gapMs >= 250 && gapMs <= 2500) {
        _fixIntervalMs = ((_fixIntervalMs * 3 + gapMs) ~/ 4).clamp(450, 1600);
      }
    }

    final LocationPoint? displayed = _interpolatedPuckPoint;
    if (displayed == null) {
      // First fix acquired — anchor instantly, nothing to glide from yet.
      _previousPuckPoint = null;
      _targetPuckPoint = newFix;
      _interpolatedPuckPoint = newFix;
      return;
    }
    if (newFix.lat == displayed.lat && newFix.lng == displayed.lng) return;
    // Stationary jitter is invisible at every usable zoom, and a glide is not
    // free: a full-interval tween per fix keeps Flutter animating (and the
    // native map redrawing) for most of every second, which pins map screens
    // to the GPU's frame time even when the rider has not moved at all. Anchor
    // the newest fix silently instead and skip the tween under 0.8 m.
    final double movedM =
        haversineKm(displayed.lat, displayed.lng, newFix.lat, newFix.lng) *
        1000.0;
    if (movedM < 0.8) {
      _puckInterpolationController.stop();
      _previousPuckPoint = null;
      _targetPuckPoint = newFix;
      _interpolatedPuckPoint = newFix;
      return;
    }
    _previousPuckPoint = displayed;
    _targetPuckPoint = newFix;
    _puckInterpolationController.duration = Duration(
      milliseconds: _fixIntervalMs,
    );
    _puckInterpolationController.forward(from: 0.0);
  }

  /// Creates the annotation managers once the basemap style is loaded.
  ///
  /// A style swap (terrain toggle) destroys every custom source and layer, so
  /// the generation counter is bumped here and the overlays are rebuilt against
  /// the fresh style. Both calls are idempotent and swallow teardown races.
  void _onMapboxStyleLoaded(StyleLoadedEventData data) {
    _styleGeneration++;
    _boundaryAttempt = 0;
    // A new style wipes every native annotation too: the cached handles are
    // stale, and the trail must be re-minted on the fresh annotation layer.
    _trailLineAnnotation = null;
    _glideLineAnnotation = null;
    _glideFromPoint = null;
    _puckAuraAnnotation = null;
    _puckDotAnnotation = null;
    _lastSyncedTrailLength = 0;
    _diag('style loaded gen=$_styleGeneration');
    unawaited(_attachMapboxTrail());
    unawaited(_attachBoundaryOverlays());
  }

  /// Queues one attach pass, dropping it when the canvas is already gone.
  void _scheduleBoundaryAttach(Duration delay) {
    Future<void>.delayed(delay, () {
      if (!mounted) return;
      unawaited(_attachBoundaryOverlays());
    });
  }

  /// Adds the Agusan del Norte LGU polygons and Cabadbaran's barangay
  /// polygons to the live style, retrying on a bounded backoff.
  ///
  /// The style-loaded event alone is not trusted: on some devices it arrives
  /// before the Flutter listeners are subscribed, after which the map renders
  /// bare forever. [MapCanvasWidget._onMapboxCreated] and the terrain toggle
  /// therefore kick the same pass themselves, and the generation check keeps
  /// it to one successful attach per style.
  ///
  /// The layers are inserted below the style's first symbol layer so place
  /// labels stay crisp above the fills; when no symbol layer can be found the
  /// layers are appended, which is still correct, just above the labels.
  Future<void> _attachBoundaryOverlays() async {
    final MapboxMap? map = _mapboxMap;
    if (map == null) return;
    if (_boundaryAttachedGeneration == _styleGeneration) return;
    if (_boundaryAttachInFlight) {
      _boundaryAttachQueued = true;
      return;
    }
    _boundaryAttachInFlight = true;
    final int generation = _styleGeneration;
    try {
      // Replays (saved trips) show the recorded distance line only: never
      // load the 500 KB boundary pack nor add province-wide fills for a
      // thumbnail. Any layers left from an earlier pass are dropped.
      if (!widget.showBoundaries) {
        await _removeBoundaryLayers(map);
        _boundaryAttachedGeneration = generation;
        return;
      }
      final BoundaryOverlays? overlays = await BoundaryOverlayRepository
          .instance
          .load();
      if (!mounted) return;
      if (overlays == null) {
        // Nothing to draw (missing/corrupt asset): never spin on it.
        _boundaryAttachedGeneration = generation;
        _diag('overlays unavailable');
        return;
      }
      final MapboxMap? live = _mapboxMap;
      if (live == null || generation != _styleGeneration) return;

      // A retry must not trip over the leftovers of a previous partial add.
      await _removeBoundaryLayers(live);

      final String? anchor = await _firstSymbolLayerId(live);
      _diag('attach gen=$generation anchor=$anchor');

      // ── Cities and municipalities ─────────────────────────────────────
      await live.style.addSource(
        GeoJsonSource(id: _lguSourceId, data: overlays.lguGeoJson),
      );
      // White casing under the border line keeps the municipal edges legible
      // over the dark satellite terrain style as well as over streets.
      await _addBoundaryLayer(
        live,
        anchor,
        LineLayer(
          id: _lguCasingLayerId,
          sourceId: _lguSourceId,
          lineColor: Colors.white.withValues(alpha: 0.45).toARGB32(),
          lineWidthExpression: <Object>[
            'case',
            <Object>[
              '==',
              <Object>['get', 'is_focus_city'],
              true,
            ],
            5.4,
            3.4,
          ],
          lineJoin: LineJoin.ROUND,
          lineOpacity: 1.0,
        ),
      );
      await _addBoundaryLayer(
        live,
        anchor,
        FillLayer(
          id: _lguFillLayerId,
          sourceId: _lguSourceId,
          // No per-pixel antialias: the province-wide fills are the most
          // expensive pass on a weak GPU, and the borders drawn above them
          // already hide the polygon edges.
          fillAntialias: false,
          fillColorExpression: <Object>[
            'case',
            <Object>[
              '==',
              <Object>['get', 'is_focus_city'],
              true,
            ],
            _colorLiteral(AppColors.primary, 0.34),
            <Object>[
              'match',
              <Object>['get', 'lgu_class'],
              'city',
              _colorLiteral(AppColors.primary, 0.22),
              _colorLiteral(AppColors.primary, 0.16),
            ],
          ],
        ),
      );

      // ── Cabadbaran barangays ──────────────────────────────────────────
      await live.style.addSource(
        GeoJsonSource(id: _barangaySourceId, data: overlays.barangayGeoJson),
      );
      await _addBoundaryLayer(
        live,
        anchor,
        FillLayer(
          id: _barangayFillLayerId,
          sourceId: _barangaySourceId,
          minZoom: 10.5,
          fillAntialias: false,
          fillColor: AppColors.secondary.withValues(alpha: 0.10).toARGB32(),
        ),
      );
      await _addBoundaryLayer(
        live,
        anchor,
        LineLayer(
          id: _barangayLineLayerId,
          sourceId: _barangaySourceId,
          minZoom: 10.5,
          // Solid, not dashed: at these widths the dashes read as broken
          // segments instead of a single continuous barangay boundary.
          lineColor: AppColors.primary.withValues(alpha: 0.95).toARGB32(),
          lineWidth: 1.2,
          lineJoin: LineJoin.ROUND,
          lineOpacity: 1.0,
        ),
      );

      // The LGU border goes last: the barangay fill was covering its inside
      // half, which made every municipal edge look washed out and thinner
      // than the seam it sits on.
      await _addBoundaryLayer(
        live,
        anchor,
        LineLayer(
          id: _lguLineLayerId,
          sourceId: _lguSourceId,
          lineColorExpression: <Object>[
            'case',
            <Object>[
              '==',
              <Object>['get', 'is_focus_city'],
              true,
            ],
            _colorLiteral(AppColors.primary, 1.0),
            _colorLiteral(AppColors.primary, 0.95),
          ],
          lineWidthExpression: <Object>[
            'case',
            <Object>[
              '==',
              <Object>['get', 'is_focus_city'],
              true,
            ],
            3.4,
            2.2,
          ],
          lineJoin: LineJoin.ROUND,
          lineOpacity: 1.0,
        ),
      );

      if (generation != _styleGeneration) return;
      _boundaryAttachedGeneration = generation;
      _boundaryAttempt = 0;
      await _applyBoundaryVisibility(live);
      _diag(
        'attached gen=$generation visible=$_boundariesVisible '
        'lgus=${overlays.lguCount} brgy=${overlays.barangayCount}',
      );
    } catch (error) {
      _boundaryAttempt++;
      _diag(
        'attach failed gen=$generation attempt=$_boundaryAttempt :: $error',
      );
      if (mounted &&
          generation == _styleGeneration &&
          _boundaryAttempt < _boundaryMaxAttempts) {
        // The style is often still settling when the map surface appears.
        _scheduleBoundaryAttach(_boundaryRetryDelay);
      } else {
        // Give up for now; the hexagon pill can try again from scratch.
        _boundaryAttempt = 0;
      }
    } finally {
      _boundaryAttachInFlight = false;
      if (_boundaryAttachQueued) {
        _boundaryAttachQueued = false;
        _scheduleBoundaryAttach(const Duration(milliseconds: 50));
      }
    }
  }

  /// Drops any boundary layers/sources left behind by an interrupted attach.
  Future<void> _removeBoundaryLayers(MapboxMap map) async {
    for (final String layerId in _boundaryLayerIds) {
      try {
        await map.style.removeStyleLayer(layerId);
      } catch (_) {
        // Not present in this style — nothing to clean up.
      }
    }
    for (final String sourceId in <String>[_lguSourceId, _barangaySourceId]) {
      try {
        await map.style.removeStyleSource(sourceId);
      } catch (_) {
        // Not present in this style — nothing to clean up.
      }
    }
  }

  /// A Mapbox colour literal for use *inside* an expression.
  ///
  /// The plugin converts plain colour properties (ARGB ints) to `rgba(...)`
  /// itself, but expression values are forwarded verbatim, where a bare int is
  /// read as RGBA — which silently turns a dark green with 20% alpha into a
  /// nearly invisible dark red. A CSS string means the same thing in every
  /// style version, so every expression colour goes through here.
  static String _colorLiteral(Color color, [double? alpha]) {
    final double effectiveAlpha = (alpha ?? color.a).clamp(0.0, 1.0);
    final int r = (color.r * 255).round();
    final int g = (color.g * 255).round();
    final int b = (color.b * 255).round();
    return 'rgba($r, $g, $b, ${effectiveAlpha.toStringAsFixed(3)})';
  }

  /// Debug-only breadcrumb for the overlay attach, which is otherwise silent:
  /// a failure there just leaves the basemap bare.
  void _diag(String message) {
    if (!kDebugMode) return;
    debugPrint('FF-BOUND $message');
  }

  /// Inserts a layer below the style's first symbol layer, falling back to an
  /// append when no symbol layer exists or the anchor has disappeared.
  Future<void> _addBoundaryLayer(
    MapboxMap map,
    String? anchor,
    Layer layer,
  ) async {
    if (anchor != null) {
      try {
        await map.style.addLayer(layer, LayerPosition(below: anchor));
        return;
      } catch (_) {
        // Anchor vanished with a style rebuild — append instead.
      }
    }
    await map.style.addLayer(layer);
  }

  /// The id of the first layer of the style's trailing symbol (label) block,
  /// so the boundary fills can be inserted underneath every label while still
  /// sitting **above** roads, bridges and buildings. See
  /// [firstLabelBlockLayerId] for why the first symbol layer is the wrong
  /// anchor on Streets-style basemaps.
  Future<String?> _firstSymbolLayerId(MapboxMap map) async {
    try {
      final Object? style = jsonDecode(await map.style.getStyleJSON());
      if (style is Map) {
        final Object? layers = style['layers'];
        if (layers is List) return firstLabelBlockLayerId(layers);
      }
    } catch (_) {
      // A style JSON read failure just means "append on top".
    }
    return null;
  }

  Future<void> _applyBoundaryVisibility(MapboxMap map) async {
    final String value = _boundariesVisible ? 'visible' : 'none';
    for (final String layerId in _boundaryLayerIds) {
      try {
        await map.style.setStyleLayerProperty(layerId, 'visibility', value);
      } catch (_) {
        // Layer not in this style yet — the next attach handles it.
      }
    }
  }

  void _toggleBoundaries() {
    final bool next = !_boundariesVisible;
    setState(() => _boundariesVisible = next);
    final MapboxMap? map = _mapboxMap;
    if (map == null) return;
    unawaited(_applyBoundaryVisibility(map));
    if (next) unawaited(_attachBoundaryOverlays());
  }

  Future<void> _attachMapboxTrail() async {
    final map = _mapboxMap;
    if (map == null) return;
    // Attach as soon as the canvas has any live geo content to mirror: a
    // breadcrumb trail (live trip / replay) or a standalone position puck.
    if (widget.trail == null && widget.currentLocation == null) return;
    try {
      _trailLineManager ??= await map.annotations
          .createPolylineAnnotationManager();
      _trailPuckManager ??= await map.annotations
          .createCircleAnnotationManager();
      await _syncMapboxTrail();
    } catch (_) {
      // Annotation manager races during teardown are non-fatal.
    }
  }

  /// Mirrors the Kalman breadcrumb trail + puck onto the live Mapbox map
  /// (device-only; the vector painter handles tests and fallbacks).
  Future<void> _syncMapboxTrail() async {
    final map = _mapboxMap;
    final lineManager = _trailLineManager;
    final puckManager = _trailPuckManager;
    if (map == null || lineManager == null || puckManager == null) return;
    // Covered by another route: no annotation or camera work is visible, so
    // skip it entirely and resync from `didChangeDependencies` on return.
    if (!_routeVisible) return;
    final LocationPoint? puckPoint = widget.showLocationPuck
        ? _effectivePuckPoint
        : null;
    final List<LocationPoint> trail = (widget.trail ?? const <LocationPoint>[])
        .where((LocationPoint p) => p.lat.isFinite && p.lng.isFinite)
        .toList(growable: false);

    // The breadcrumb line deliberately stops one fix short of the newest
    // breadcrumb while the puck is shown: that newest fix is the *target* of
    // the glide, and drawing it here would put the line ahead of the dot for
    // the whole glide window — exactly the desync this avoids. The short
    // segment from the previous fix to the interpolated puck (see
    // [_updateMapboxGlideLine]) closes the gap and moves with the dot.
    final int lineCount = puckPoint != null && trail.length >= 2
        ? trail.length - 1
        : trail.length;
    final bool rebuildLine =
        lineCount >= 2 && lineCount != _lastSyncedTrailLength;
    final bool dropLine = lineCount < 2 && _trailLineAnnotation != null;
    if (!rebuildLine && !dropLine && puckPoint == null) {
      // Style may not be loaded yet — retry once it is.
      return;
    }
    if (_mapboxTrailSyncing) return;
    _mapboxTrailSyncing = true;
    try {
      // Breadcrumb line — rebuilt only when the geometry actually changed, so
      // a fix that only moves the puck costs no full-trail copy at all.
      if (rebuildLine) {
        _lastSyncedTrailLength = lineCount;
        final lineGeometry = LineString(
          coordinates: _polylineCoordinates(trail.sublist(0, lineCount)),
        );
        final PolylineAnnotation? line = _trailLineAnnotation;
        if (line == null) {
          _trailLineAnnotation = await lineManager.create(
            PolylineAnnotationOptions(
              geometry: lineGeometry,
              lineColor: _trailLineColor,
              lineWidth: _trailLineWidth,
              lineOpacity: _trailLineOpacity,
            ),
          );
        } else {
          // Mutate the existing annotation: `deleteAll` + `create` made the
          // native style re-tessellate and swap buffers every second, which
          // showed up as a periodic hitch in long recordings.
          line.geometry = lineGeometry;
          await lineManager.update(line);
        }
      } else if (dropLine) {
        final PolylineAnnotation stale = _trailLineAnnotation!;
        _trailLineAnnotation = null;
        _lastSyncedTrailLength = 0;
        try {
          await lineManager.delete(stale);
        } catch (_) {
          // Already gone with a style rebuild — nothing to clean up.
        }
      }

      // Location puck — minted once (even with an empty trail / single fix
      // so the user sees themselves immediately), then glided per frame by
      // the interpolation ticker through the native update channel.
      if (puckPoint != null) {
        await _ensureMapboxPuck(puckManager, puckPoint);
        final bool pushed = _updateMapboxPuck(puckPoint);
        if (trail.length >= 2) {
          _glideFromPoint = trail[trail.length - 2];
          await _ensureMapboxGlideLine(lineManager, puckPoint);
          if (pushed) _updateMapboxGlideLine(puckPoint);
        } else {
          await _removeMapboxGlideLine(lineManager);
        }
      } else {
        await _removeMapboxGlideLine(lineManager);
      }

      // History replay: fit the full recorded corridor (Point A → Point B)
      // into the viewport once, with margin padding on every side.
      if (widget.fitToBounds && trail.length >= 2 && !_boundsFitApplied) {
        _boundsFitApplied = true;
        await _fitMapboxCameraToBounds(map, trail);
      }

      // Camera: glide to the user's first acquired real fix, then keep the
      // puck centered only when it has actually drifted away. Re-issuing
      // `easeTo` on every fix used to restart an 800 ms camera animation
      // forever, which kept the native basemap redrawing every frame (and any
      // frosted pane above it re-blurring every frame). A 3 m dead band makes
      // tracking idle when the rider is already in frame while still snapping
      // back after a pan or a fast move — and it is tight enough that a rider
      // in motion is recentred on every fix, in step with the puck's glide.
      final LocationPoint? cameraTarget = widget.showLocationPuck
          ? _rawPuckPoint
          : null;
      if (cameraTarget != null && !widget.fitToBounds) {
        bool recenter = !_centeredOnUserOnce;
        if (!recenter && widget.followPuck) {
          try {
            final CameraState state = await map.getCameraState();
            final double driftM =
                haversineKm(
                  state.center.coordinates.lat.toDouble(),
                  state.center.coordinates.lng.toDouble(),
                  cameraTarget.lat,
                  cameraTarget.lng,
                ) *
                1000.0;
            recenter = driftM > 3.0;
          } catch (_) {
            // A camera read race just skips this fix's re-centre.
          }
        }
        if (recenter) {
          final bool first = !_centeredOnUserOnce;
          _centeredOnUserOnce = true;
          final CameraOptions camera = CameraOptions(
            center: Point(
              coordinates: Position(cameraTarget.lng, cameraTarget.lat),
            ),
            zoom: 15.5,
            pitch: 0,
            bearing: 0,
          );
          // While following, the camera takes the same time as the puck
          // glide, so the two travel together instead of the map drifting
          // ahead of the dot and snapping back on the next fix.
          await map.easeTo(
            camera,
            MapAnimationOptions(
              duration: first ? 800 : _fixIntervalMs,
            ),
          );
        }
      }
    } catch (_) {
      // Camera/annotation races during teardown are non-fatal.
    } finally {
      _mapboxTrailSyncing = false;
    }
  }

  static const int _trailLineColor = 0xFF23422A;
  static const double _trailLineWidth = 4.0;
  static const double _trailLineOpacity = 0.9;

  /// Converts the filtered trail into native line coordinates.
  ///
  /// Long recordings are sampled with a stride so the payload handed to the
  /// platform channel stays bounded (about 600 points) instead of growing all
  /// the way to the 1,200-point trail cap — the drawn line is visually
  /// identical because fixes land metres apart.
  List<Position> _polylineCoordinates(List<LocationPoint> points) {
    final int stride = points.length > 600 ? 2 : 1;
    final List<Position> coords = <Position>[];
    for (int i = 0; i < points.length; i += stride) {
      final LocationPoint p = points[i];
      coords.add(Position(p.lng, p.lat));
    }
    // Never lose the newest fix: the line must reach the rider's position.
    final LocationPoint last = points.last;
    if (coords.isEmpty ||
        coords.last.lng != last.lng ||
        coords.last.lat != last.lat) {
      coords.add(Position(last.lng, last.lat));
    }
    return coords;
  }

  /// Mints the two-layer native puck (accuracy aura + solid dot) exactly
  /// once per style; every later movement rides the cheap `update` channel
  /// so the puck glides frame-by-frame instead of hopping per GPS fix.
  Future<void> _ensureMapboxPuck(
    CircleAnnotationManager manager,
    LocationPoint point,
  ) async {
    if (_puckAuraAnnotation != null && _puckDotAnnotation != null) return;
    try {
      // Clears anything a style reload may have auto-restored, then re-mints
      // the puck pair exactly once for the current style.
      await manager.deleteAll();
      _puckAuraAnnotation = null;
      _puckDotAnnotation = null;
      _puckAuraAnnotation = await manager.create(
        CircleAnnotationOptions(
          geometry: Point(coordinates: Position(point.lng, point.lat)),
          circleColor: AppColors.secondary.toARGB32(),
          circleOpacity: 0.28,
          circleRadius: 16.0, // accuracy aura
        ),
      );
      _puckDotAnnotation = await manager.create(
        CircleAnnotationOptions(
          geometry: Point(coordinates: Position(point.lng, point.lat)),
          circleColor: AppColors.primary.toARGB32(),
          circleRadius: 6.0,
          circleStrokeColor: Colors.white.toARGB32(),
          circleStrokeWidth: 2.0,
        ),
      );
    } catch (_) {
      // Annotation races during teardown are non-fatal.
    }
  }

  /// Throttled (~30 Hz) glide of the native puck pair so the circles sail
  /// smoothly between fixes without flooding the platform channel: every push
  /// is two Pigeon round-trips on the same thread Mapbox renders on, so a
  /// lower cadence leaves more frame budget for the basemap itself.
  ///
  /// Returns true when the pair was actually pushed, so the caller can keep the
  /// glide segment on exactly the same cadence (and never draw it ahead of the
  /// dot).
  bool _updateMapboxPuck(LocationPoint point) {
    final CircleAnnotationManager? manager = _trailPuckManager;
    final CircleAnnotation? aura = _puckAuraAnnotation;
    final CircleAnnotation? dot = _puckDotAnnotation;
    if (manager == null || aura == null || dot == null) return false;
    final DateTime now = DateTime.now();
    if (_lastPuckNativePush != null &&
        now.difference(_lastPuckNativePush!).inMilliseconds < 32) {
      return false;
    }
    // Sub-decimetre movement is invisible at any usable zoom: skip the push.
    final Point previous = dot.geometry;
    final double metres =
        haversineKm(
          previous.coordinates.lat.toDouble(),
          previous.coordinates.lng.toDouble(),
          point.lat,
          point.lng,
        ) *
        1000.0;
    if (metres < 0.05) return false;
    _lastPuckNativePush = now;
    try {
      aura.geometry = Point(coordinates: Position(point.lng, point.lat));
      dot.geometry = Point(coordinates: Position(point.lng, point.lat));
      unawaited(manager.update(aura));
      unawaited(manager.update(dot));
      return true;
    } catch (_) {
      // Annotation races during teardown are non-fatal.
      return false;
    }
  }

  /// Mints the live glide segment once per style: a two-vertex polyline from
  /// the previous breadcrumb to the puck's interpolated position.
  Future<void> _ensureMapboxGlideLine(
    PolylineAnnotationManager manager,
    LocationPoint to,
  ) async {
    final LocationPoint? from = _glideFromPoint;
    if (from == null) return;
    final LineString geometry = _glideGeometry(from, to);
    final PolylineAnnotation? line = _glideLineAnnotation;
    if (line != null) return;
    try {
      _glideLineAnnotation = await manager.create(
        PolylineAnnotationOptions(
          geometry: geometry,
          lineColor: _trailLineColor,
          lineWidth: _trailLineWidth,
          lineOpacity: _trailLineOpacity,
        ),
      );
    } catch (_) {
      // Annotation races during teardown are non-fatal.
    }
  }

  /// Moves the live glide segment's free end onto the puck. Two vertices are
  /// cheap to re-tessellate, unlike the full breadcrumb line, so this can run
  /// at the puck's own cadence.
  void _updateMapboxGlideLine(LocationPoint to) {
    final PolylineAnnotationManager? manager = _trailLineManager;
    final PolylineAnnotation? line = _glideLineAnnotation;
    final LocationPoint? from = _glideFromPoint;
    if (manager == null || line == null || from == null) return;
    try {
      line.geometry = _glideGeometry(from, to);
      unawaited(manager.update(line));
    } catch (_) {
      // Annotation races during teardown are non-fatal.
    }
  }

  LineString _glideGeometry(LocationPoint from, LocationPoint to) {
    return LineString(
      coordinates: <Position>[
        Position(from.lng, from.lat),
        Position(to.lng, to.lat),
      ],
    );
  }

  Future<void> _removeMapboxGlideLine(
    PolylineAnnotationManager manager,
  ) async {
    final PolylineAnnotation? line = _glideLineAnnotation;
    _glideLineAnnotation = null;
    _glideFromPoint = null;
    if (line == null) return;
    try {
      await manager.delete(line);
    } catch (_) {
      // Already gone with a style rebuild — nothing to clean up.
    }
  }

  /// Automatic bounding-box camera fit for history replays: computes the
  /// geographic bounds of the recorded corridor, pads them by 20% of their
  /// span plus a 20% viewport margin, then eases the camera so Point A
  /// (pickup), Point B (drop-off) and the complete traveled route are 100%
  /// visible, centered and scaled in the frame.
  Future<void> _fitMapboxCameraToBounds(
    MapboxMap map,
    List<LocationPoint> trail,
  ) async {
    var minLat = trail.first.lat;
    var maxLat = trail.first.lat;
    var minLng = trail.first.lng;
    var maxLng = trail.first.lng;
    for (final LocationPoint p in trail) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLng = math.min(minLng, p.lng);
      maxLng = math.max(maxLng, p.lng);
    }
    final Size viewport = context.size ?? const Size(320, 300);
    final double marginPx = math.max(16.0, viewport.shortestSide * 0.14);
    final double fitWidth = math.max(1.0, viewport.width - marginPx * 2);
    final double fitHeight = math.max(1.0, viewport.height - marginPx * 2);

    // Web-Mercator zoom that frames the corridor. Computing it here (instead
    // of asking the native camera) keeps the replay stable: the platform fit
    // ran before the surface was measured and fell back to a world view, so a
    // trip recorded standing still opened on the whole Philippines.
    const double tileSize = 512.0;
    double zoomFor(double pixels, double span) {
      if (span <= 0) return 22.0;
      return math.log(pixels * 360.0 / (tileSize * span)) / math.ln2;
    }

    final double lngSpan = (maxLng - minLng).abs();
    double mercatorY(double lat) =>
        math.log(math.tan(math.pi / 4 + (lat * math.pi / 180) / 2)) *
        180 /
        math.pi;
    final double latSpan = (mercatorY(maxLat) - mercatorY(minLat)).abs();

    double zoom = math.min(
      zoomFor(fitWidth, lngSpan),
      zoomFor(fitHeight, latSpan),
    );
    // A street-level window for a stationary trip, never a country view and
    // never an aerial speck; long corridors keep their natural fit.
    zoom = zoom.clamp(9.0, 16.5);

    try {
      await map.easeTo(
        CameraOptions(
          center: Point(
            coordinates: Position((minLng + maxLng) / 2, (minLat + maxLat) / 2),
          ),
          zoom: zoom,
          pitch: 0,
          bearing: 0,
        ),
        MapAnimationOptions(duration: 600),
      );
    } catch (_) {
      // Camera races during map teardown are non-fatal.
    }
  }

  /// Re-centers on the user's actual position when available (real GPS),
  /// falling back to the Cabadbaran anchor otherwise.
  void _resetView() {
    Haptics.tap();
    final LocationPoint? target = _effectivePuckPoint;
    final double lat = target?.lat ?? _defaultLat;
    final double lng = target?.lng ?? _defaultLng;
    final map = _mapboxMap;
    if (map != null) {
      unawaited(
        map.flyTo(
          CameraOptions(
            center: Point(coordinates: Position(lng, lat)),
            zoom: _defaultZoom,
            bearing: 0,
            pitch: 0,
          ),
          MapAnimationOptions(duration: 900),
        ),
      );
      return;
    }
    _transformController.value = Matrix4.identity();
  }

  void _toggleTerrain() {
    Haptics.selection();
    setState(() {
      _isTerrainMode = !_isTerrainMode;
    });
    final map = _mapboxMap;
    if (map != null) {
      // The style swap wipes every custom source. Bump the generation here so
      // the rebuild is queued even if the style-loaded event never arrives.
      _styleGeneration++;
      _boundaryAttachedGeneration = null;
      _boundaryAttempt = 0;
      _diag('terrain swap gen=$_styleGeneration');
      // Satellite-streets doubles as the "terrain" layer on the live map.
      unawaited(
        map.style.setStyleURI(
          _isTerrainMode
              ? MapboxStyles.SATELLITE_STREETS
              : MapboxStyles.MAPBOX_STREETS,
        ),
      );
      _scheduleBoundaryAttach(const Duration(milliseconds: 1200));
      _scheduleBoundaryAttach(const Duration(milliseconds: 2600));
      // The fresh style rebuilds every annotation layer — drop the cached
      // puck + trail mirrors so the next sync re-mints them cleanly.
      _puckAuraAnnotation = null;
      _puckDotAnnotation = null;
      _trailLineAnnotation = null;
      _glideLineAnnotation = null;
      _glideFromPoint = null;
      _lastSyncedTrailLength = 0;
    }
  }

  /// Zooms the viewport about its center, clamped to the same bounds as the
  /// InteractiveViewer pinch gestures.
  void _zoomBy(double factor) {
    Haptics.tap();
    final map = _mapboxMap;
    if (map != null) {
      unawaited(_zoomMapbox(map, factor > 1.0 ? 0.5 : -0.5));
      return;
    }

    final Size? canvasSize = context.size;
    if (canvasSize == null || canvasSize.isEmpty) return;

    final Matrix4 current = _transformController.value;
    final double currentScale = current.getMaxScaleOnAxis();
    final double targetScale = (currentScale * factor).clamp(0.85, 2.5);
    if ((targetScale - currentScale).abs() < 0.01) return;

    final Offset center = canvasSize.center(Offset.zero);
    final Matrix4 toOrigin = Matrix4.identity()
      ..translateByDouble(-center.dx, -center.dy, 0.0, 1.0);
    final Matrix4 zoom = Matrix4.identity()
      ..scaleByDouble(
        targetScale / currentScale,
        targetScale / currentScale,
        1.0,
        1.0,
      );
    final Matrix4 back = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0.0, 1.0);

    _transformController.value = back * zoom * toOrigin * current;
  }

  /// Eases the live Mapbox camera to a relative zoom step.
  Future<void> _zoomMapbox(MapboxMap map, double delta) async {
    try {
      final CameraState state = await map.getCameraState();
      if (!mounted) return;
      final double target = (state.zoom + delta).clamp(3.0, 18.0);
      await map.easeTo(
        CameraOptions(zoom: target),
        MapAnimationOptions(duration: 350),
      );
    } catch (_) {
      // Camera races during map teardown are non-fatal for HUD controls.
    }
  }

  /// Geometry of the floating map control cluster (44pt pills + gaps).
  static const double _controlPillExtent = 44;
  static const double _controlPillGap = 8;

  /// Bottom zone reserved for the corner-floating snap-to-puck toggle
  /// (14px bottom margin + 44pt pill + breathing gap) — the control
  /// cluster glides up to keep the whole set clear of it.
  static const double _bottomOverlayReserve = 72;

  /// Self-aware control cluster with symmetrical clearance: on tall
  /// canvases the whole four-pill set rests in its natural spot; when the
  /// viewport shrinks (the record card expanding on the live trip), the
  /// entire set glides so that the gap from the top pill to the header is
  /// exactly equal to the gap from the bottom pill to the snap-to-puck
  /// toggle — never crowding the header, never covered by the toggle.
  Widget _buildAdaptiveControlPills(double canvasHeight) {
    final List<Widget> pills = [
      _SpringGlassPill(
        tooltip: 'Re-center map view',
        icon: Icons.my_location,
        onTap: _resetView,
      ),
      _SpringGlassPill(
        tooltip: 'Toggle terrain / street layer',
        icon: Icons.layers,
        isActive: _isTerrainMode,
        onTap: _toggleTerrain,
      ),
      _SpringGlassPill(
        tooltip: 'Toggle city/municipality and barangay boundaries',
        icon: Icons.hexagon_outlined,
        isActive: _boundariesVisible,
        onTap: _toggleBoundaries,
      ),
      _SpringGlassPill(
        tooltip: 'Zoom in',
        icon: Icons.add,
        onTap: () => _zoomBy(1.25),
      ),
      _SpringGlassPill(
        tooltip: 'Zoom out',
        icon: Icons.remove,
        onTap: () => _zoomBy(0.8),
      ),
    ];
    final double columnHeight =
        pills.length * _controlPillExtent +
        (pills.length - 1) * _controlPillGap;
    // Top boundary the set must respect: on the live trip map the app bar
    // ends exactly at the canvas top edge, so the boundary is the edge
    // itself; on the fare map the floating header deck hangs inside the
    // canvas, so the boundary sits just below it.
    final double headerBottom = widget.isLiveRecording
        ? 0.0
        : widget.statusTopOffset + 42;
    // Natural resting spot below the in-map status pill band.
    final double restingTop = widget.statusTopOffset + 42;
    // Top edge of the corner-floating snap-to-puck toggle zone.
    final double puckButtonTop = canvasHeight - _bottomOverlayReserve;
    // Vertical travel interval between the two boundaries.
    final double availableSpace = puckButtonTop - headerBottom;

    final double top;
    if (restingTop + columnHeight <= puckButtonTop) {
      // Abundant canvas (card collapsed / fare map): natural resting spot.
      top = restingTop;
    } else if (availableSpace >= columnHeight) {
      // Glide: perfectly symmetrical — the gap from the top pill to the
      // header equals the gap from the bottom pill to the puck button.
      final double equalGap = (availableSpace - columnHeight) / 2;
      top = headerBottom + equalGap;
    } else {
      // Extremely short canvas: the set physically cannot fit between both
      // zones — keep the bottom pill clear of the toggle and the top pill
      // inside the canvas, never escaping either edge.
      top = (puckButtonTop - columnHeight).clamp(0.0, restingTop);
    }
    return AnimatedPositioned(
      top: top,
      right: 12,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int index = 0; index < pills.length; index++) ...[
            if (index > 0) const SizedBox(height: _controlPillGap),
            pills[index],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: widget.height,
      color: _isTerrainMode
          ? const Color(0xFFE8EFE5)
          : AppColors.surfaceContainerLow,
      // Self-aware HUD layout: overlays measure the live canvas each build
      // and reposition themselves so map controls, floating buttons and
      // Mapbox ornaments can never cover one another, whatever the
      // viewport or deck state.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints canvasConstraints) {
          final double canvasHeight = canvasConstraints.maxHeight;
          return Stack(
            children: [
              // Interactive basemap — the live native Mapbox map on real devices,
              // with the stylized custom-painted vector basemap as the fallback
              // under `flutter test` (and web).
              Positioned.fill(
                // Repaint isolation: the map layer (platform view or vector
                // painter) never drags the HUD pills into its paint passes and
                // vice versa — every overlay repaints inside its own layer.
                child: RepaintBoundary(
                  child: _mapboxRuntimeAvailable
                      ? _nativeMapWidget ??= MapWidget(
                          key: const ValueKey('farefair-mapbox-canvas'),
                          // The plugin defaults to `VD` (Virtual Display), which
                          // round-trips every rendered map frame through a
                          // virtual display and costs 3-5x the frame time — the
                          // whole app stutters while a map is on screen.
                          // Texture Layer Hybrid Composition hands the map's
                          // surface straight to the compositor instead.
                          androidHostingMode:
                              // ignore: experimental_member_use
                              AndroidPlatformViewHostingMode.TLHC_VD,
                          // The style is swapped imperatively by the terrain
                          // pill, so the widget instance can be minted once.
                          styleUri: _isTerrainMode
                              ? MapboxStyles.SATELLITE_STREETS
                              : MapboxStyles.MAPBOX_STREETS,
                          onMapCreated: _onMapboxCreated,
                          onStyleLoadedListener: _onMapboxStyleLoaded,
                        )
                      : InteractiveViewer(
                          transformationController: _transformController,
                          minScale: 0.85,
                          maxScale: 2.5,
                          boundaryMargin: const EdgeInsets.all(40),
                          child: AnimatedBuilder(
                            animation: _animController,
                            builder: (context, _) {
                              // Frame-gated pulse (non-forceful FPS saver): the
                              // progress is quantized to ~20 steps/s so
                              // shouldRepaint skips most vsync frames while the
                              // map is idle — while the gliding puck still
                              // repaints at full frame rate (its interpolated
                              // position changes every tick). No frame-rate cap.
                              final double gatedPulse =
                                  (_animController.value * 60).roundToDouble() /
                                  60;
                              return RepaintBoundary(
                                child: CustomPaint(
                                  painter: MindanaoVectorMapPainter(
                                    pulseProgress: gatedPulse,
                                    isLive: widget.isLiveRecording,
                                    isTerrain: _isTerrainMode,
                                    trail: _paintedTrail(),
                                    currentLocation: _effectivePuckPoint,
                                    showLocationPuck: widget.showLocationPuck,
                                    anchorLat: widget.anchorLat,
                                    anchorLng: widget.anchorLng,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ),

              // Top GPS Status Floating Glass Pill
              if (widget.showHudOverlays)
                Positioned(
                  top: widget.statusTopOffset,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: LiquidGlassContainer(
                      tint: widget.isLiveRecording
                          ? AppColors.inverseSurface
                          : AppColors.surfaceContainerLowest,
                      tintOpacity: 0.92,
                      blurSigma: 12,
                      borderRadius: BorderRadius.circular(20),
                      borderColor: widget.isLiveRecording
                          ? Colors.white.withValues(alpha: 0.30)
                          : Colors.white.withValues(alpha: 0.55),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: widget.isLiveRecording
                                  ? AppColors.secondaryFixed
                                  : AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _gpsStatusText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSm.copyWith(
                                fontWeight: FontWeight.w600,
                                color: widget.isLiveRecording
                                    ? AppColors.inverseOnSurface
                                    : AppColors.onSurface,
                              ),
                            ),
                          ),
                          if (!widget.isLiveRecording) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '• ${widget.centroLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // Rolling Distance / Fare Telemetry Pill (map overlay)
              if (!widget.isLiveRecording && widget.fareEstimateText != null)
                Positioned(
                  top: widget.statusTopOffset + 42,
                  left: 12,
                  child: LiquidGlassContainer(
                    tint: AppColors.surfaceContainerLowest,
                    tintOpacity: 0.90,
                    blurSigma: 12,
                    borderRadius: BorderRadius.circular(14),
                    borderColor: Colors.white.withValues(alpha: 0.60),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x12000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.route,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: RollingNumberText(
                            value: widget.distanceText,
                            style: AppTypography.labelSm.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          width: 1,
                          height: 14,
                          color: AppColors.outlineVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: RollingNumberText(
                            value: widget.fareEstimateText!,
                            style: AppTypography.labelSm.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Live Bearing Compass Chip
              if (widget.isLiveRecording)
                Positioned(
                  top: widget.statusTopOffset + 42,
                  left: 16,
                  child: LiquidGlassContainer(
                    tint: AppColors.surface,
                    tintOpacity: 0.92,
                    blurSigma: 12,
                    borderRadius: BorderRadius.circular(12),
                    borderColor: Colors.white.withValues(alpha: 0.55),
                    boxShadow: const [
                      BoxShadow(color: Color(0x0F000000), blurRadius: 4),
                    ],
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Bearing ',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          'NW 312°',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Compact zoom corridor for replay sheets (independent from the
              // full HUD overlay stack) — pinch gestures stay live on both the
              // Mapbox runtime and the fallback vector map.
              if (widget.showZoomControls && !widget.showHudOverlays)
                Positioned(
                  top: widget.statusTopOffset + 42,
                  right: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SpringGlassPill(
                        tooltip: 'Zoom in',
                        icon: Icons.add,
                        onTap: () => _zoomBy(1.25),
                      ),
                      const SizedBox(height: 8),
                      _SpringGlassPill(
                        tooltip: 'Zoom out',
                        icon: Icons.remove,
                        onTap: () => _zoomBy(0.8),
                      ),
                    ],
                  ),
                ),

              // Floating Frosted Glass Map Control Pills (spring tap feedback).
              // Self-aware layout: the column measures the canvas and folds
              // into a compact 2x2 cluster whenever the full-height column
              // would invade the bottom floating-button zone — controls and
              // floating buttons detect each other and never overlap.
              if (widget.showHudOverlays)
                _buildAdaptiveControlPills(canvasHeight),

              // Active Route Context Callout Card (bottom overlay on the map)
              if (!widget.isLiveRecording && widget.showRouteCallout)
                Positioned(
                  bottom: 20,
                  left: 16,
                  right: 16,
                  child: LiquidGlassContainer(
                    tint: AppColors.surfaceContainerLowest,
                    tintOpacity: 0.94,
                    blurSigma: 14,
                    borderRadius: BorderRadius.circular(14),
                    borderColor: Colors.white.withValues(alpha: 0.55),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0F000000),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.near_me,
                            color: AppColors.onSecondaryContainer,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pickup hotspot',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                widget.originName,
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
                        const SizedBox(width: 8),
                        Flexible(
                          child: RollingNumberText(
                            value: widget.distanceText,
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Frosted glass map control pill with an elastic squash-and-release spring
/// micro-interaction and tactile tap feedback.
class _SpringGlassPill extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool isActive;

  const _SpringGlassPill({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.isActive = false,
  });

  @override
  State<_SpringGlassPill> createState() => _SpringGlassPillState();
}

class _SpringGlassPillState extends State<_SpringGlassPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          Haptics.tap();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.86 : 1.0,
          duration: _pressed
              ? const Duration(milliseconds: 130)
              : const Duration(milliseconds: 560),
          curve: _pressed ? Curves.easeOutCubic : Curves.elasticOut,
          // Universal 44x44 pt minimum tap target: the compact visual pill
          // floats inside a guaranteed-size opaque hit zone.
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: LiquidGlassContainer(
                tint: widget.isActive
                    ? AppColors.primaryContainer
                    : AppColors.surfaceContainerLowest,
                tintOpacity: 0.94,
                blurSigma: 10,
                borderRadius: BorderRadius.circular(14),
                borderColor: Colors.white.withValues(alpha: 0.55),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
                padding: const EdgeInsets.all(9),
                child: Icon(
                  widget.icon,
                  size: 18,
                  color: widget.isActive
                      ? AppColors.onPrimary
                      : AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom-painted stylized Mindanao vector basemap: district parcels, park
/// patches, river tributaries, road grid and arterial highway beneath an
/// animated projected route with a soft glow halo, marching dash centerline,
/// a traveling pulse comet, staggered radar ripples, distinct origin /
/// destination pin badges and the Kalman-filtered live tracking puck with a
/// pulsating accuracy aura and heading arrow.
///
/// All basemap paths, metrics and paints are cached per (size, terrain) in a
/// single geometry slot, so the 60/120 FPS pulse animation repaints without
/// re-allocating a single Path or recomputing PathMetrics (zero-jank paint).
class MindanaoVectorMapPainter extends CustomPainter {
  final double pulseProgress;
  final bool isLive;
  final bool isTerrain;

  /// Geographic anchor (active city center) the fallback vector canvas
  /// projects live GPS positions against.
  final double anchorLat;
  final double anchorLng;

  /// Kalman-smoothed breadcrumb trail (live recording or history replay).
  /// When present it replaces the decorative synthetic route.
  final List<LocationPoint>? trail;

  /// Latest Kalman-smoothed user location (real GPS). Rendered as the
  /// standalone tracking puck when no breadcrumb trail is present — e.g.
  /// the Fare Map home window.
  final LocationPoint? currentLocation;

  /// Whether the tracking puck is rendered at [currentLocation].
  final bool showLocationPuck;

  MindanaoVectorMapPainter({
    required this.pulseProgress,
    required this.isLive,
    this.isTerrain = false,
    this.trail,
    this.currentLocation,
    this.showLocationPuck = true,
    this.anchorLat = 9.1157,
    this.anchorLng = 125.5427,
  });

  /// Single-slot basemap geometry cache (see [_BasemapGeometry]).
  static _BasemapGeometry? _geometryCache;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final _BasemapGeometry geo = _obtainGeometry(w, h, isTerrain);

    // Background Canvas Fill
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), geo.bgPaint);

    // District Parcels (soft barangay blocks for glassmorphic depth)
    const blockRadius = Radius.circular(12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.06, h * 0.07, w * 0.20, h * 0.14),
        blockRadius,
      ),
      geo.blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.56, h * 0.05, w * 0.24, h * 0.10),
        blockRadius,
      ),
      geo.blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.62, h * 0.55, w * 0.26, h * 0.16),
        blockRadius,
      ),
      geo.blockPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.09, h * 0.58, w * 0.16, h * 0.12),
        blockRadius,
      ),
      geo.blockPaint,
    );

    // Green Belt / Park Patch
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.80, h * 0.36),
        width: w * 0.30,
        height: h * 0.22,
      ),
      geo.parkPaint,
    );

    // River Tributary (Agusan River representation)
    canvas.drawPath(geo.riverPath, geo.riverOuterPaint);
    canvas.drawPath(geo.riverPath, geo.riverInnerPaint);

    // Grid Secondary Roads
    canvas.drawLine(
      Offset(20, h * 0.1),
      Offset(w * 0.95, h * 0.22),
      geo.roadPaint,
    );
    canvas.drawLine(
      Offset(30, h * 0.42),
      Offset(w * 0.92, h * 0.5),
      geo.roadPaint,
    );
    canvas.drawLine(
      Offset(-10, h * 0.74),
      Offset(w * 1.05, h * 0.78),
      geo.roadPaint,
    );
    canvas.drawLine(
      Offset(w * 0.2, -10),
      Offset(w * 0.24, h + 10),
      geo.roadPaint,
    );
    canvas.drawLine(
      Offset(w * 0.75, -10),
      Offset(w * 0.8, h + 10),
      geo.roadPaint,
    );

    // Major Arterial Highway (CM Recto / Bajada / McArthur Hwy)
    canvas.drawPath(geo.highwayPath, geo.arterialOuterPaint);
    canvas.drawPath(geo.highwayPath, geo.arterialInnerPaint);

    // Live breadcrumb / replay trail: renders the actual Kalman-smoothed
    // geometry, milestone pins and the animated tracking puck, replacing
    // the decorative synthetic route below.
    if (trail != null && trail!.length >= 2) {
      _paintTrail(canvas, size);
      return;
    }

    // Standalone tracking puck (Fare Map home): the user's real Kalman-
    // smoothed position, projected relative to the province canvas anchor and
    // rendered with accuracy disc, pulse aura and heading arrow — whether
    // or not a live recording is running.
    if (currentLocation != null && showLocationPuck) {
      final LocationPoint location = currentLocation!;
      if (location.lat.isFinite && location.lng.isFinite) {
        _drawPuck(
          canvas,
          _projectGeoToCanvas(location, size),
          location.heading,
          location.accuracy,
        );
      }
    }

    // ── Decorative synthetic route (no live trail provided) ──────────────
    // Geometry, metrics and paints come straight from the basemap cache —
    // nothing is re-allocated per animation frame.
    final Offset origin = geo.routeOrigin;
    final Offset dest = geo.routeDest;
    final Path routePath = geo.routePath;
    final PathMetric? routeMetric = geo.routeMetric;

    // 1 · Soft glow halo bleeding under the route line.
    canvas.drawPath(routePath, geo.routeGlowPaint);

    // 2 · Solid casing + brighter core line.
    canvas.drawPath(routePath, geo.routeCasingPaint);
    canvas.drawPath(routePath, geo.routeCorePaint);

    // 3 · Marching dash centerline ticking along the trajectory.
    if (routeMetric != null) {
      final dashPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.80)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      const dashLength = 7.0;
      const dashGap = 8.0;
      for (double d = 0; d < routeMetric.length; d += dashLength + dashGap) {
        canvas.drawPath(
          routeMetric.extractPath(
            d,
            (d + dashLength).clamp(0.0, routeMetric.length),
          ),
          dashPaint,
        );
      }
    }

    // 4 · Glowing route pulse comet traveling origin → destination.
    if (routeMetric != null) {
      final double cometT = (pulseProgress * 0.999).clamp(0.0, 1.0);
      final tangent = routeMetric.getTangentForOffset(
        routeMetric.length * cometT,
      );
      if (tangent != null) {
        final cometGlowPaint = Paint()
          ..color = AppColors.secondary.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
        canvas.drawCircle(tangent.position, 7, cometGlowPaint);
        final cometRingPaint = Paint()
          ..color = AppColors.primary.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(tangent.position, 5.5, cometRingPaint);
        canvas.drawCircle(tangent.position, 2.6, Paint()..color = Colors.white);
      }
    }

    // 5 · Staggered radar ripple rings pulsing out of the origin hotspot.
    for (int i = 0; i < 3; i++) {
      final double phase = (pulseProgress + i / 3) % 1.0;
      final ripplePaint = Paint()
        ..color = AppColors.secondary.withValues(alpha: (1.0 - phase) * 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawCircle(origin, 12 + (phase * 34), ripplePaint);
    }

    // 6 · Distinct origin / destination teardrop pin badges.
    _drawPinBadge(canvas, dest, AppColors.tertiaryContainer);
    _drawPinBadge(canvas, origin, AppColors.primary);

    // 7 · Live recording cursor gliding along the trajectory.
    if (isLive && routeMetric != null) {
      final double liveT = (pulseProgress * 0.999).clamp(0.0, 1.0);
      final liveTangent = routeMetric.getTangentForOffset(
        routeMetric.length * liveT,
      );
      if (liveTangent != null) {
        final liveGlowPaint = Paint()
          ..color = AppColors.primary.withValues(alpha: 0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        canvas.drawCircle(liveTangent.position, 11, liveGlowPaint);
        canvas.drawCircle(
          liveTangent.position,
          5,
          Paint()..color = AppColors.primary,
        );
        canvas.drawCircle(
          liveTangent.position,
          2,
          Paint()..color = Colors.white,
        );
      }
    }
  }

  /// Paints the live breadcrumb / replay trail with milestone pins and the
  /// Kalman tracking puck.
  void _paintTrail(Canvas canvas, Size size) {
    final List<Offset> projected = fitTrailToBox(trail!, size, paddingPx: 38.0);
    if (projected.length < 2) return;

    final Path trailPath = Path()
      ..moveTo(projected.first.dx, projected.first.dy);
    for (final Offset p in projected.skip(1)) {
      trailPath.lineTo(p.dx, p.dy);
    }

    final Paint glowPaint = Paint()
      ..color = AppColors.secondary.withValues(alpha: 0.30)
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(trailPath, glowPaint);

    final Paint casingPaint = Paint()
      ..color = const Color(0xFF23422A)
      ..strokeWidth = 5.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(trailPath, casingPaint);

    final Paint corePaint = Paint()
      ..color = const Color(0xFF4C7A52)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(trailPath, corePaint);

    // Origin milestone pin (green teardrop).
    _drawPinBadge(canvas, projected.first, AppColors.primary);

    if (isLive) {
      // Live trip: animated tracking puck rides the latest Kalman fix.
      final LocationPoint last = trail!.last;
      _drawPuck(canvas, projected.last, last.heading, last.accuracy);
    } else {
      // Replay: destination milestone pin (amber teardrop).
      _drawPinBadge(canvas, projected.last, AppColors.tertiaryContainer);
    }
  }

  /// Projects the user's real geographic position onto the decorative
  /// vector canvas: meters ENU offsets relative to the active city anchor,
  /// scaled so ~4 km spans the canvas width. Distant users clamp to the
  /// canvas edge so the puck is always visible.
  Offset _projectGeoToCanvas(LocationPoint point, Size size) {
    const double mPerDegLat = 110574.0;
    final double mPerDegLng = 111320.0 * math.cos(anchorLat * math.pi / 180.0);
    const double canvasSpanM = 4000.0;

    final double dyM = (point.lat - anchorLat) * mPerDegLat;
    final double dxM = (point.lng - anchorLng) * mPerDegLng;
    final double scale = size.width / canvasSpanM;
    final double cx = size.width * 0.5 + dxM * scale;
    final double cy = size.height * 0.62 + dyM * scale;

    const double margin = 24.0;
    return Offset(
      cx.clamp(margin, size.width - margin),
      cy.clamp(margin, size.height - margin),
    );
  }

  /// Kalman tracking puck: pulsating accuracy aura, solid accuracy disc,
  /// puck body and a directional heading arrow (canvas y-down → north up).
  void _drawPuck(
    Canvas canvas,
    Offset center,
    double headingDeg,
    double accuracyM,
  ) {
    // Staggered pulsating aura rings.
    for (int i = 0; i < 2; i++) {
      final double phase = (pulseProgress + i / 2) % 1.0;
      final Paint auraPaint = Paint()
        ..color = AppColors.secondary.withValues(alpha: (1.0 - phase) * 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(center, 9 + phase * 15, auraPaint);
    }

    // Solid accuracy disc.
    final Paint discPaint = Paint()
      ..color = AppColors.secondary.withValues(alpha: 0.16);
    canvas.drawCircle(center, 7 + accuracyM.clamp(1.0, 12.0) * 0.55, discPaint);

    // Puck body, hairline ring and white core.
    final Paint puckPaint = Paint()..color = AppColors.primary;
    canvas.drawCircle(center, 6.2, puckPaint);
    final Paint ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, 6.2, ringPaint);
    canvas.drawCircle(center, 2.4, Paint()..color = Colors.white);

    // Directional heading arrow.
    final double cart = MadLocationFilter.azimuthToCartesianRad(headingDeg);
    final Offset dir = Offset(math.cos(cart), -math.sin(cart));
    final Offset perp = Offset(-dir.dy, dir.dx);
    final Path arrowPath = Path()
      ..moveTo(center.dx + dir.dx * 16, center.dy + dir.dy * 16)
      ..lineTo(
        center.dx + dir.dx * 7 + perp.dx * 3.4,
        center.dy + dir.dy * 7 + perp.dy * 3.4,
      )
      ..lineTo(
        center.dx + dir.dx * 7 - perp.dx * 3.4,
        center.dy + dir.dy * 7 - perp.dy * 3.4,
      )
      ..close();
    canvas.drawPath(arrowPath, Paint()..color = Colors.white);
  }

  /// Returns the cached basemap geometry, rebuilding only when the canvas
  /// size or terrain mode changes.
  static _BasemapGeometry _obtainGeometry(double w, double h, bool terrain) {
    final _BasemapGeometry? cached = _geometryCache;
    if (cached != null &&
        cached.w == w &&
        cached.h == h &&
        cached.terrain == terrain) {
      return cached;
    }
    final _BasemapGeometry built = _BasemapGeometry.build(w, h, terrain);
    _geometryCache = built;
    return built;
  }

  /// Teardrop map pin badge with a white core dot and a soft drop shadow.
  void _drawPinBadge(Canvas canvas, Offset anchor, Color color) {
    final Offset headCenter = Offset(anchor.dx, anchor.dy - 16);

    // Soft drop shadow beneath the badge.
    final shadowPaint = Paint()
      ..color = const Color(0x24000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawCircle(Offset(headCenter.dx, headCenter.dy + 2), 8, shadowPaint);

    final pinPaint = Paint()..color = color;

    // Teardrop tail tapering into the anchor point.
    final tailPath = Path()
      ..moveTo(anchor.dx - 4.4, anchor.dy - 12)
      ..lineTo(anchor.dx + 4.4, anchor.dy - 12)
      ..lineTo(anchor.dx, anchor.dy)
      ..close();
    canvas.drawPath(tailPath, pinPaint);

    // Head + white core.
    canvas.drawCircle(headCenter, 7, pinPaint);
    canvas.drawCircle(headCenter, 2.8, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant MindanaoVectorMapPainter oldDelegate) {
    return oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.isLive != isLive ||
        oldDelegate.isTerrain != isTerrain ||
        !identical(oldDelegate.trail, trail) ||
        !identical(oldDelegate.currentLocation, currentLocation) ||
        oldDelegate.showLocationPuck != showLocationPuck ||
        oldDelegate.anchorLat != anchorLat ||
        oldDelegate.anchorLng != anchorLng;
  }
}

/// Immutable basemap geometry bundle: every path, paint and path metric
/// derived from the canvas size and terrain mode. Built once per layout
/// change and reused across all 60/120 FPS pulse animation frames, so the
/// high-frequency `paint()` pass performs zero geometry allocations.
class _BasemapGeometry {
  final double w;
  final double h;
  final bool terrain;

  final Paint bgPaint;
  final Paint blockPaint;
  final Paint parkPaint;
  final Paint riverOuterPaint;
  final Paint riverInnerPaint;
  final Paint roadPaint;
  final Paint arterialOuterPaint;
  final Paint arterialInnerPaint;
  final Path riverPath;
  final Path highwayPath;
  final Path routePath;
  final Offset routeOrigin;
  final Offset routeDest;
  final PathMetric? routeMetric;
  final Paint routeGlowPaint;
  final Paint routeCasingPaint;
  final Paint routeCorePaint;

  _BasemapGeometry({
    required this.w,
    required this.h,
    required this.terrain,
    required this.bgPaint,
    required this.blockPaint,
    required this.parkPaint,
    required this.riverOuterPaint,
    required this.riverInnerPaint,
    required this.roadPaint,
    required this.arterialOuterPaint,
    required this.arterialInnerPaint,
    required this.riverPath,
    required this.highwayPath,
    required this.routePath,
    required this.routeOrigin,
    required this.routeDest,
    required this.routeMetric,
    required this.routeGlowPaint,
    required this.routeCasingPaint,
    required this.routeCorePaint,
  });

  static _BasemapGeometry build(double w, double h, bool terrain) {
    final Paint riverOuterPaint = Paint()
      ..color = terrain ? const Color(0xFFB0CDDE) : const Color(0xFFCDDBF1)
      ..strokeWidth = 36
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint riverInnerPaint = Paint()
      ..color = terrain ? const Color(0xFFC7DEEC) : const Color(0xFFD5E4F9)
      ..strokeWidth = 24
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Path riverPath = Path()
      ..moveTo(-20, h * 0.15)
      ..cubicTo(w * 0.2, h * 0.2, w * 0.35, h * 0.45, w * 0.42, h * 0.65)
      ..cubicTo(w * 0.48, h * 0.8, w * 0.6, h * 0.9, w * 0.8, h * 1.1);

    final Path highwayPath = Path()
      ..moveTo(w * 0.1, h * 0.85)
      ..lineTo(w * 0.35, h * 0.55)
      ..lineTo(w * 0.55, h * 0.35)
      ..lineTo(w * 0.9, h * 0.18);

    final Offset routeOrigin = Offset(w * 0.35, h * 0.55);
    final Offset routeDest = Offset(w * 0.2, h * 0.85);
    final Path routePath = Path()
      ..moveTo(routeOrigin.dx, routeOrigin.dy)
      ..cubicTo(
        w * 0.28,
        h * 0.65,
        w * 0.22,
        h * 0.75,
        routeDest.dx,
        routeDest.dy,
      );
    // PathMetrics is a single-pass lazy iterable: capture the first contour
    // metric in one iteration instead of probing isEmpty before .first.
    final routeMetricsIterator = routePath.computeMetrics().iterator;
    final PathMetric? routeMetric = routeMetricsIterator.moveNext()
        ? routeMetricsIterator.current
        : null;

    return _BasemapGeometry(
      w: w,
      h: h,
      terrain: terrain,
      bgPaint: Paint()
        ..color = terrain ? const Color(0xFFE9F2E6) : const Color(0xFFEEF4FF),
      blockPaint: Paint()
        ..color = (terrain ? const Color(0xFFDCEBD8) : const Color(0xFFE2ECFF))
            .withValues(alpha: 0.85),
      parkPaint: Paint()
        ..color = (terrain ? const Color(0xFFC9E5C5) : const Color(0xFFD8ECD6))
            .withValues(alpha: 0.95),
      riverOuterPaint: riverOuterPaint,
      riverInnerPaint: riverInnerPaint,
      roadPaint: Paint()
        ..color = terrain ? const Color(0xFFDCE6D5) : const Color(0xFFE5EFFF)
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
      arterialOuterPaint: Paint()
        ..color = const Color(0xFFC1EEBC)
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
      arterialInnerPaint: Paint()
        ..color = const Color(0xFFABD0AF)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
      riverPath: riverPath,
      highwayPath: highwayPath,
      routePath: routePath,
      routeOrigin: routeOrigin,
      routeDest: routeDest,
      routeMetric: routeMetric,
      routeGlowPaint: Paint()
        ..color = AppColors.secondary.withValues(alpha: 0.30)
        ..strokeWidth = 10
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      routeCasingPaint: Paint()
        ..color = const Color(0xFF23422A)
        ..strokeWidth = 5.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
      routeCorePaint: Paint()
        ..color = const Color(0xFF4C7A52)
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }
}
