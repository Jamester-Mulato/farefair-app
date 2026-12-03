import 'package:flutter/material.dart';

import '../models/trip_record.dart';
import 'mapbox_route_panel.dart';

/// Two maps, one frame: the recorded breadcrumbs on the left, the shortest
/// road route on the right.
///
/// Both panels are projected from the same bounds, so a bend in one sits at
/// the same place in the other. Without a shared frame each map would scale
/// itself to fill its box and the pair would be decoration, not evidence.
class RouteMapPair extends StatelessWidget {
  const RouteMapPair({
    super.key,
    required this.actual,
    this.reference,
    required this.actualKm,
    this.referenceKm,
    this.height = 190,
    this.backdrop = const Color(0xFFEDEBE2),
    this.gridColor = const Color(0xFFF6F4EC),
    this.trailColor = const Color(0xFF17304D),
    this.referenceColor = const Color(0xFFD9822B),
    this.startColor = const Color(0xFF17304D),
    this.endColor = const Color(0xFFB42F17),
    this.textColor = const Color(0xFF15211D),
    this.quietColor = const Color(0xFF5B6660),
    this.lineColor = const Color(0xFFE1DDD1),
  });

  final List<RoutePoint> actual;
  final List<RoutePoint>? reference;
  final double actualKm;
  final double? referenceKm;
  final double height;

  final Color backdrop;
  final Color gridColor;
  final Color trailColor;
  final Color referenceColor;
  final Color startColor;
  final Color endColor;
  final Color textColor;
  final Color quietColor;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    final List<RoutePoint>? road = reference;
    final List<RoutePoint> frame = <RoutePoint>[...actual, ...?road];

    final Widget trailPanel = _panel(
      title: 'Your trail',
      distance: actualKm,
      color: trailColor,
      child: MapboxRoutePanel(
        points: actual,
        frame: frame,
        color: trailColor,
        height: height,
        startColor: startColor,
        endColor: endColor,
        fallbackBackdrop: backdrop,
        fallbackGrid: gridColor,
      ),
    );

    final Widget roadPanel = _panel(
      title: 'Shortest road',
      distance: referenceKm,
      color: referenceColor,
      child: road == null || road.length < 2
          ? _placeholder()
          : MapboxRoutePanel(
              points: road,
              frame: frame,
              color: referenceColor,
              casing: true,
              height: height,
              startColor: startColor,
              endColor: endColor,
              fallbackBackdrop: backdrop,
              fallbackGrid: gridColor,
            ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth >= 300) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: trailPanel),
              const SizedBox(width: 10),
              Expanded(child: roadPanel),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            trailPanel,
            const SizedBox(height: 12),
            roadPanel,
          ],
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: backdrop,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: lineColor),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        'No road route\nfor this ride',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, height: 1.4, color: quietColor),
      ),
    );
  }

  Widget _panel({
    required String title,
    required double? distance,
    required Color color,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: 18,
              height: 6,
              child: CustomPaint(painter: _SwatchPainter(color: color)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.7,
                  color: quietColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          distance == null ? '\u2014' : '${distance.toStringAsFixed(2)} km',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final double y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(covariant _SwatchPainter oldDelegate) =>
      oldDelegate.color != color;
}
