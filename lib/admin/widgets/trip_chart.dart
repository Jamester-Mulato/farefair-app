import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../theme/admin_theme.dart';

/// Seven-day trip volume chart, painted to match the SVG in the HTML console.
class TripVolumeChart extends StatelessWidget {
  const TripVolumeChart({super.key, required this.trips});

  final List<TripRecord> trips;

  @override
  Widget build(BuildContext context) {
    final data = _TripChartData.fromTrips(trips);
    return AspectRatio(
      aspectRatio: 700 / 208,
      child: Semantics(
        label: 'Trip estimates per day over the last seven days',
        value: '${data.total} trips recorded across the seven-day window.',
        child: CustomPaint(
          painter: _TripChartPainter(data),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _DayPoint {
  _DayPoint(this.date, this.count);

  final DateTime date;
  final int count;
}

class _TripChartData {
  _TripChartData(this.days, this.peak, this.step);

  final List<_DayPoint> days;
  final int peak;
  final int step;

  int get yMax => step * 4;

  int get total => days.fold<int>(0, (sum, day) => sum + day.count);

  static _TripChartData fromTrips(List<TripRecord> trips) {
    final today = AdminFormat.startOfDay(DateTime.now());
    final days = <DateTime>[
      for (var offset = 6; offset >= 0; offset -= 1)
        today.subtract(Duration(days: offset)),
    ];
    final counts = <String, int>{
      for (final day in days) AdminFormat.dateKey(day): 0,
    };
    for (final trip in trips) {
      final key = AdminFormat.dateKey(trip.timestamp);
      if (counts.containsKey(key)) counts[key] = counts[key]! + 1;
    }
    final points = <_DayPoint>[
      for (final day in days) _DayPoint(day, counts[AdminFormat.dateKey(day)] ?? 0),
    ];
    final peak = points.fold<int>(1, (max, point) => math.max(max, point.count));
    final step = math.max(1, (peak / 4).ceil());
    return _TripChartData(points, peak, step);
  }
}

class _TripChartPainter extends CustomPainter {
  const _TripChartPainter(this.data);

  final _TripChartData data;

  static const double _width = 700;
  static const double _height = 208;
  static const double _left = 34;
  static const double _right = 12;
  static const double _top = 12;
  static const double _bottom = 28;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / _width;
    final scaleY = size.height / _height;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    const innerW = _width - _left - _right;
    const innerH = _height - _top - _bottom;
    const baseline = _top + innerH;

    final points = <Offset>[];
    for (var i = 0; i < data.days.length; i += 1) {
      final x = data.days.length == 1
          ? _left + innerW / 2
          : _left + (i / (data.days.length - 1)) * innerW;
      final y = _top + innerH * (1 - data.days[i].count / data.yMax);
      points.add(Offset(x, y));
    }

    // Grid lines and value labels.
    final gridPaint = Paint()
      ..color = AdminColors.lineSoft
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i += 1) {
      final value = data.step * i;
      final y = _top + innerH * (1 - value / data.yMax);
      canvas.drawLine(
        Offset(_left, y),
        Offset(_width - _right, y),
        gridPaint,
      );
      _paintText(
        canvas,
        '$value',
        Offset(_left - 8, y + 3),
        fontSize: 9,
        color: AdminColors.muted2,
        align: TextAlign.right,
      );
    }

    if (points.isNotEmpty) {
      final line = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i += 1) {
        line.lineTo(points[i].dx, points[i].dy);
      }

      final area = Path.from(line)
        ..lineTo(points.last.dx, baseline)
        ..lineTo(points.first.dx, baseline)
        ..close();

      final areaPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0x6BABD0AF),
            Color(0x00ABD0AF),
          ],
        ).createShader(const Rect.fromLTWH(_left, _top, innerW, innerH));
      canvas.drawPath(area, areaPaint);

      final linePaint = Paint()
        ..color = AdminColors.forest700
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(line, linePaint);

      final dotFill = Paint()..color = Colors.white;
      final dotStroke = Paint()
        ..color = AdminColors.forest700
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final point in points) {
        canvas.drawCircle(point, 3.4, dotFill);
        canvas.drawCircle(point, 3.4, dotStroke);
      }
    }

    // Weekday labels.
    for (var i = 0; i < points.length; i += 1) {
      final day = data.days[i].date;
      _paintText(
        canvas,
        '${AdminFormat.weekday(day)} ${day.day}',
        Offset(points[i].dx, _height - 6),
        fontSize: 9,
        color: AdminColors.muted2,
        align: TextAlign.center,
      );
    }

    canvas.restore();
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset position, {
    required double fontSize,
    required Color color,
    required TextAlign align,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: fontSize, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.center => position.dx - painter.width / 2,
      TextAlign.right => position.dx - painter.width,
      _ => position.dx,
    };
    painter.paint(canvas, Offset(dx, position.dy - painter.height / 2));
  }

  @override
  bool shouldRepaint(_TripChartPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.data.total != data.total ||
      !_samePoints(oldDelegate.data.days, data.days);

  bool _samePoints(List<_DayPoint> a, List<_DayPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i += 1) {
      if (a[i].count != b[i].count || a[i].date != b[i].date) return false;
    }
    return true;
  }
}
