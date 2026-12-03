import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/trip_record.dart';
import '../theme/app_colors.dart';

/// A schematic map of the ride: the recorded trail in solid colour, the
/// ordinary road route dashed underneath it.
///
/// This is deliberately not a basemap. The screen's job is to compare two
/// lines that share the same coordinate space, and a schematic keeps the
/// comparison legible at any zoom without hiding it behind street detail.
class RouteComparisonMap extends StatelessWidget {
  const RouteComparisonMap({
    super.key,
    required this.actual,
    this.reference,
    this.frame,
    this.showTrail = true,
    this.showReference = true,
    this.height = 220,
    this.backdrop = const Color(0xFFEEF4FF),
    this.gridColor = const Color(0xFFD8E3F5),
    this.trailColor = AppColors.primary,
    this.referenceColor = const Color(0xFF7A8BA6),
    this.startColor = const Color(0xFF1D7A46),
    this.endColor = AppColors.stopRed,
  });

  final List<RoutePoint> actual;
  final List<RoutePoint>? reference;

  /// Points that define the view. Pass the union of both geometries when two
  /// maps are shown side by side so they share one scale and offset.
  final List<RoutePoint>? frame;

  final bool showTrail;
  final bool showReference;
  final double height;

  /// Paper and grid of the schematic.
  final Color backdrop;
  final Color gridColor;

  /// The recorded trail, and the ordinary road route under it.
  final Color trailColor;
  final Color referenceColor;

  /// Pickup and drop-off pins.
  final Color startColor;
  final Color endColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: RouteComparisonPainter(
              actual: actual,
              reference: reference,
              frame: frame,
              showTrail: showTrail,
              showReference: showReference,
              backdrop: backdrop,
              gridColor: gridColor,
              trailColor: trailColor,
              referenceColor: referenceColor,
              startColor: startColor,
              endColor: endColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Painter behind [RouteComparisonMap].
class RouteComparisonPainter extends CustomPainter {
  RouteComparisonPainter({
    required this.actual,
    this.reference,
    this.frame,
    this.showTrail = true,
    this.showReference = true,
    this.backdrop = const Color(0xFFEEF4FF),
    this.gridColor = const Color(0xFFD8E3F5),
    this.trailColor = AppColors.primary,
    this.referenceColor = const Color(0xFF7A8BA6),
    this.startColor = const Color(0xFF1D7A46),
    this.endColor = AppColors.stopRed,
  });

  final List<RoutePoint> actual;
  final List<RoutePoint>? reference;
  final List<RoutePoint>? frame;
  final bool showTrail;
  final bool showReference;
  final Color backdrop;
  final Color gridColor;
  final Color trailColor;
  final Color referenceColor;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint back = Paint()..color = backdrop;
    canvas.drawRect(Offset.zero & size, back);
    _drawGrid(canvas, size);

    final List<RoutePoint> a = _usable(actual);
    final List<RoutePoint> r = _usable(reference ?? const <RoutePoint>[]);
    if (a.length < 2 && r.length < 2) {
      _drawEmpty(canvas, size);
      return;
    }

    final List<RoutePoint> framePoints = _usable(frame ?? const <RoutePoint>[])
        .isNotEmpty
        ? _usable(frame!)
        : <RoutePoint>[...a, ...r];
    final _Projector project = _Projector(
      size: size,
      points: framePoints,
    );

    if (showReference && r.length >= 2) {
      _drawPolyline(
        canvas,
        r.map(project.toOffset).toList(growable: false),
        Paint()
          ..color = referenceColor.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
        dashed: true,
      );
    }

    if (showTrail && a.length >= 2) {
      final List<Offset> line = a.map(project.toOffset).toList(growable: false);
      _drawPolyline(
        canvas,
        line,
        Paint()
          ..color = trailColor.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 13
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      _drawPolyline(
        canvas,
        line,
        Paint()
          ..color = trailColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final List<RoutePoint> ends = showTrail && a.isNotEmpty ? a : r;
    if (ends.isEmpty) return;
    _pin(canvas, project.toOffset(ends.first), startColor, false);
    _pin(canvas, project.toOffset(ends.last), endColor, true);
  }

  void _drawGrid(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    const double step = 28;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  void _drawEmpty(Canvas canvas, Size size) {
    final TextPainter text = TextPainter(
      text: const TextSpan(
        text: 'No trail recorded',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF7A8BA6),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      canvas,
      Offset((size.width - text.width) / 2, (size.height - text.height) / 2),
    );
  }

  void _drawPolyline(
    Canvas canvas,
    List<Offset> points,
    Paint paint, {
    bool dashed = false,
  }) {
    if (!dashed) {
      final Path path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final Offset point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
      return;
    }

    const double dash = 7;
    const double gap = 5;
    for (int i = 1; i < points.length; i += 1) {
      final Offset from = points[i - 1];
      final Offset to = points[i];
      final double length = (to - from).distance;
      if (length == 0) continue;
      final Offset unit = (to - from) / length;
      double travelled = 0;
      while (travelled < length) {
        final double end = math.min(travelled + dash, length);
        canvas.drawLine(
          from + unit * travelled,
          from + unit * end,
          paint,
        );
        travelled = end + gap;
      }
    }
  }

  void _pin(Canvas canvas, Offset at, Color color, bool square) {
    canvas.drawCircle(
      at,
      9,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    if (square) {
      canvas.drawRect(
        Rect.fromCenter(center: at, width: 9, height: 9),
        Paint()..color = color,
      );
    } else {
      canvas.drawCircle(at, 5, Paint()..color = color);
    }
    canvas.drawCircle(
      at,
      square ? 0.1 : 5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  List<RoutePoint> _usable(List<RoutePoint> points) => points
      .where((RoutePoint p) => p.lat.isFinite && p.lng.isFinite)
      .toList(growable: false);

  @override
  bool shouldRepaint(RouteComparisonPainter oldDelegate) =>
      oldDelegate.actual != actual ||
      oldDelegate.reference != reference ||
      oldDelegate.frame != frame ||
      oldDelegate.showTrail != showTrail ||
      oldDelegate.showReference != showReference ||
      oldDelegate.backdrop != backdrop ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.trailColor != trailColor ||
      oldDelegate.referenceColor != referenceColor ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor;
}

/// Fits a set of coordinates into the canvas with a uniform scale, correcting
/// longitude for the latitude so the shape is not stretched.
class _Projector {
  _Projector({required this.size, required List<RoutePoint> points}) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;
    double latSum = 0;

    for (final RoutePoint point in points) {
      minLat = math.min(minLat, point.lat);
      maxLat = math.max(maxLat, point.lat);
      minLng = math.min(minLng, point.lng);
      maxLng = math.max(maxLng, point.lng);
      latSum += point.lat;
    }

    final double meanLat = points.isEmpty ? 0 : latSum / points.length;
    _lngScale = math.cos(meanLat * 0.017453292519943295);

    final double spanX = math.max((maxLng - minLng) * _lngScale, 1e-6);
    final double spanY = math.max(maxLat - minLat, 1e-6);

    const double pad = 22;
    final double usableWidth = math.max(size.width - pad * 2, 1);
    final double usableHeight = math.max(size.height - pad * 2, 1);
    _scale = math.min(usableWidth / spanX, usableHeight / spanY);

    final double drawnWidth = spanX * _scale;
    final double drawnHeight = spanY * _scale;
    _offsetX = (size.width - drawnWidth) / 2;
    _offsetY = (size.height - drawnHeight) / 2;

    _minLat = minLat;
    _minLng = minLng;
  }

  final Size size;
  late final double _lngScale;
  late final double _scale;
  late final double _offsetX;
  late final double _offsetY;
  late final double _minLat;
  late final double _minLng;

  Offset toOffset(RoutePoint point) => Offset(
    _offsetX + (point.lng - _minLng) * _lngScale * _scale,
    size.height - _offsetY - (point.lat - _minLat) * _scale,
  );
}
