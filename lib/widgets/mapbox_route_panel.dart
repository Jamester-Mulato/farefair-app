import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;

import '../models/trip_record.dart';
import 'route_comparison_map.dart';

/// True when a native Mapbox surface can be created in this runtime.
///
/// `flutter test` has no platform views and no GPU surface, so the analysis
/// screen falls back to the schematic painter there; the phone always gets the
/// real basemap.
bool get mapboxPanelsAvailable {
  if (kIsWeb) return false;
  // `flutter test` sets FLUTTER_TEST to "1" or "true" depending on the runner.
  final String? flag = Platform.environment['FLUTTER_TEST'];
  if (flag == null || flag.isEmpty) return true;
  return flag == '0' || flag == 'false';
}

/// One Mapbox panel with a single polyline drawn on the real basemap.
///
/// The camera is fitted to [frame] — the shared bounds of both geometries —
/// rather than to [points], so the trail panel and the road panel open on
/// exactly the same view. Two independently fitted cameras would make the
/// comparison meaningless.
class MapboxRoutePanel extends StatefulWidget {
  const MapboxRoutePanel({
    super.key,
    required this.points,
    required this.frame,
    required this.color,
    this.casing = false,
    required this.height,
    required this.startColor,
    required this.endColor,
    this.fallbackBackdrop = const Color(0xFFEDEBE2),
    this.fallbackGrid = const Color(0xFFF6F4EC),
  });

  final List<RoutePoint> points;
  final List<RoutePoint> frame;
  final Color color;

  /// Draws a pale halo under the line, the way a directions overlay does, so
  /// the route stays legible over busy streets.
  final bool casing;
  final double height;
  final Color startColor;
  final Color endColor;

  /// Colours used by the painter fallback (tests, web).
  final Color fallbackBackdrop;
  final Color fallbackGrid;

  @override
  State<MapboxRoutePanel> createState() => _MapboxRoutePanelState();
}

class _MapboxRoutePanelState extends State<MapboxRoutePanel> {
  MapboxMap? _map;
  PolylineAnnotationManager? _lineManager;
  CircleAnnotationManager? _pinManager;
  bool _styleLoaded = false;
  bool _busy = false;
  bool _again = false;

  @override
  void didUpdateWidget(covariant MapboxRoutePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points || oldWidget.frame != widget.frame) {
      _sync();
    }
  }

  void _onCreated(MapboxMap map) {
    _map = map;
  }

  void _onStyleLoaded(StyleLoadedEventData event) {
    _styleLoaded = true;
    _lineManager = null;
    _pinManager = null;
    _sync();
  }

  Future<void> _sync() async {
    if (!_styleLoaded || _map == null) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        await _drawLine();
        await _drawPins();
        await _fitCamera();
      } while (_again);
    } catch (_) {
      // A style swap or a disposed surface can reject an annotation call.
      // The panel keeps the basemap; the next rebuild retries.
    } finally {
      _busy = false;
    }
  }

  Future<void> _drawLine() async {
    final MapboxMap map = _map!;
    final List<Position> coordinates = _positions(widget.points);
    if (coordinates.length < 2) {
      await _lineManager?.deleteAll();
      return;
    }
    _lineManager ??= await map.annotations.createPolylineAnnotationManager();
    await _lineManager!.deleteAll();
    if (widget.casing) {
      await _lineManager!.create(
        PolylineAnnotationOptions(
          geometry: LineString(coordinates: coordinates),
          lineColor: 0xF2FFFFFF,
          lineWidth: 8.0,
          lineJoin: LineJoin.ROUND,
        ),
      );
    }
    await _lineManager!.create(
      PolylineAnnotationOptions(
        geometry: LineString(coordinates: coordinates),
        lineColor: _argb(widget.color),
        lineWidth: 4.5,
        lineJoin: LineJoin.ROUND,
      ),
    );
  }

  Future<void> _drawPins() async {
    final MapboxMap map = _map!;
    final List<Position> coordinates = _positions(widget.points);
    if (coordinates.length < 2) return;
    _pinManager ??= await map.annotations.createCircleAnnotationManager();
    await _pinManager!.deleteAll();
    await _pinManager!.create(
      CircleAnnotationOptions(
        geometry: Point(coordinates: coordinates.first),
        circleColor: _argb(widget.startColor),
        circleRadius: 7,
        circleStrokeColor: 0xFFFFFFFF,
        circleStrokeWidth: 2.5,
      ),
    );
    await _pinManager!.create(
      CircleAnnotationOptions(
        geometry: Point(coordinates: coordinates.last),
        circleColor: _argb(widget.endColor),
        circleRadius: 7,
        circleStrokeColor: 0xFFFFFFFF,
        circleStrokeWidth: 2.5,
      ),
    );
  }

  Future<void> _fitCamera() async {
    final MapboxMap map = _map!;
    final List<Position> frame = _positions(widget.frame);
    if (frame.isEmpty) return;

    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;
    for (final Position p in frame) {
      final double lat = p.lat.toDouble();
      final double lng = p.lng.toDouble();
      minLat = lat < minLat ? lat : minLat;
      maxLat = lat > maxLat ? lat : maxLat;
      minLng = lng < minLng ? lng : minLng;
      maxLng = lng > maxLng ? lng : maxLng;
    }

    // A degenerate box (a perfectly straight north-south line, or a single
    // point) makes the camera solver return an absurd zoom.
    const double pad = 0.0012;
    if (maxLat - minLat < pad) {
      final double mid = (maxLat + minLat) / 2;
      minLat = mid - pad;
      maxLat = mid + pad;
    }
    if (maxLng - minLng < pad) {
      final double mid = (maxLng + minLng) / 2;
      minLng = mid - pad;
      maxLng = mid + pad;
    }

    final CameraOptions camera = await map.cameraForCoordinateBounds(
      CoordinateBounds(
        southwest: Point(coordinates: Position(minLng, minLat)),
        northeast: Point(coordinates: Position(maxLng, maxLat)),
        infiniteBounds: false,
      ),
      MbxEdgeInsets(top: 26, left: 26, bottom: 26, right: 26),
      0.0,
      0.0,
      16.5,
      null,
    );
    await map.setCamera(camera);
  }

  List<Position> _positions(List<RoutePoint> points) => points
      .where((RoutePoint p) => p.lat.isFinite && p.lng.isFinite)
      .map((RoutePoint p) => Position(p.lng, p.lat))
      .toList(growable: false);

  static int _argb(Color color) => color.toARGB32();

  @override
  Widget build(BuildContext context) {
    if (!mapboxPanelsAvailable) {
      return RouteComparisonMap(
        actual: widget.points,
        reference: const <RoutePoint>[],
        frame: widget.frame,
        showTrail: true,
        showReference: false,
        height: widget.height,
        backdrop: widget.fallbackBackdrop,
        gridColor: widget.fallbackGrid,
        trailColor: widget.color,
        startColor: widget.startColor,
        endColor: widget.endColor,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        // The page owns the gesture. Two live maps that also pan would fight
        // the scroll view.
        child: IgnorePointer(
          child: MapWidget(
            key: ValueKey<String>(
              'analysis-map-${widget.casing ? 'road' : 'trail'}',
            ),
            styleUri: MapboxStyles.MAPBOX_STREETS,
            // Texture Layer Hybrid Composition hands the map surface straight
            // to the compositor instead of round-tripping every frame through
            // a virtual display.
            // ignore: experimental_member_use
            androidHostingMode: AndroidPlatformViewHostingMode.TLHC_VD,
            onMapCreated: _onCreated,
            onStyleLoadedListener: _onStyleLoaded,
          ),
        ),
      ),
    );
  }
}
