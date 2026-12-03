/// The evidence a trip analysis hands to the model.
///
/// The fare engine already knows the printed row and the gap. What it does not
/// know is how the ride went: the trail, the shortest road route between the
/// recorded ends, the hour, and the two places. This file packages exactly
/// those facts — and the set of numbers they contain — so the model can explain
/// *why* the gap happened without being able to invent a figure.
///
/// It also writes a deterministic reading of the same facts, so the analysis
/// window still says something specific about the route, the time and the
/// pickup when the model is unreachable.
library;

import '../models/trip_record.dart';
import 'fare_overcharge.dart';
import 'trip_route_reference.dart';

/// The evidence packet plus the numbers the narrative is allowed to cite.
class TripEvidence {
  const TripEvidence({required this.packet, required this.numbers});

  /// Route, time and place facts, ready to be JSON-encoded into the prompt.
  final Map<String, Object?> packet;

  /// Every number in [packet], for `validateExplanation`.
  final Set<double> numbers;
}

/// Builds the evidence for one recorded ride.
TripEvidence buildTripEvidence({
  required TripRecord trip,
  required RouteComparison comparison,
}) {
  final List<RoutePoint> trail = trip.routePoints
      .where((RoutePoint p) => p.lat.isFinite && p.lng.isFinite)
      .toList(growable: false);

  final RoutePoint? pickup = trail.isEmpty ? null : trail.first;
  final RoutePoint? dropoff = trail.isEmpty ? null : trail.last;
  final RouteReference? reference = comparison.reference;

  final double hours = trip.durationSeconds <= 0
      ? 0
      : trip.durationSeconds / 3600;
  final double? averageSpeed = hours > 0 ? comparison.actualKm / hours : null;

  final DateTime at = trip.timestamp;
  final int hour = at.hour;
  final int minute = at.minute;

  final Map<String, Object?> route = <String, Object?>{
    'recordedKm': _round(comparison.actualKm, 2),
    if (reference != null) 'roadRouteKm': _round(reference.distanceKm, 2),
    if (reference != null) 'roadRouteMinutes': reference.durationMinutes.round(),
    'roadRouteKind': 'shortest driving route between the recorded pickup and '
        'drop-off points',
    'straightLineKm': _round(comparison.straightKm, 2),
    if (comparison.extraKm != null)
      'differenceKm': _round(comparison.extraKm!, 2),
    if (comparison.extraRatio != null)
      'differencePercent': (comparison.extraRatio! * 100).round(),
    'meanDeviationM': (comparison.deviationKm * 1000).round(),
    'maxDeviationM': (comparison.maxDeviationKm * 1000).round(),
    'farthestPointPercent': (comparison.deviationAtFraction * 100).round(),
    'onRouteSharePercent': (comparison.onRouteShare * 100).round(),
    'onRouteThresholdM': 150,
    'pickupGapM': (comparison.startGapKm * 1000).round(),
    'dropoffGapM': (comparison.endGapKm * 1000).round(),
    'recordedMinutes': comparison.trailMinutes.round(),
    if (comparison.durationRatio != null)
      'durationRatio': _round(comparison.durationRatio!, 2),
    'reading': comparison.reading,
    if (averageSpeed != null) 'averageSpeedKph': _round(averageSpeed, 1),
    if (reference != null) 'referenceSource': reference.source,
  };

  final Map<String, Object?> time = <String, Object?>{
    'recordedAt': at.toIso8601String(),
    'localTime':
        '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}',
    'localHour': hour,
    'localMinute': minute,
    'dayOfWeek': _weekday(at.weekday),
    'dayPart': _dayPart(hour),
    'isWeekend':
        at.weekday == DateTime.saturday || at.weekday == DateTime.sunday,
  };

  final Map<String, Object?> places = <String, Object?>{
    'pickup': <String, Object?>{
      'label': trip.origin,
      if (pickup != null) 'lat': _round(pickup.lat, 5),
      if (pickup != null) 'lng': _round(pickup.lng, 5),
    },
    'dropoff': <String, Object?>{
      'label': trip.destination,
      if (dropoff != null) 'lat': _round(dropoff.lat, 5),
      if (dropoff != null) 'lng': _round(dropoff.lng, 5),
    },
  };

  final Map<String, Object?> packet = <String, Object?>{
    'route': route,
    'time': time,
    'places': places,
  };

  return TripEvidence(packet: packet, numbers: _numbersIn(packet));
}

/// The deterministic reading of the route and the clock.
///
/// This is how the analysis window can still describe the ride against the
/// shortest road route, the hour and the pickup place when the provider is
/// unreachable or its answer is rejected.
extension TripEvidenceReading on TripEvidence {
  Map<String, Object?> get _route =>
      (packet['route'] as Map?)?.cast<String, Object?>() ??
      const <String, Object?>{};

  Map<String, Object?> get _time =>
      (packet['time'] as Map?)?.cast<String, Object?>() ??
      const <String, Object?>{};

  Map<String, Object?> get _places =>
      (packet['places'] as Map?)?.cast<String, Object?>() ??
      const <String, Object?>{};

  Map<String, Object?>? _place(String key) {
    final Object? value = _places[key];
    return value is Map ? value.cast<String, Object?>() : null;
  }

  /// Two to four sentences on the trail against the shortest road route.
  String? get routeReading {
    final Map<String, Object?> route = _route;
    if (route.isEmpty) return null;

    final Map<String, Object?>? pickup = _place('pickup');
    final Map<String, Object?>? dropoff = _place('dropoff');
    final Object? from = pickup?['label'];
    final Object? to = dropoff?['label'];

    final StringBuffer text = StringBuffer();
    if (from != null && to != null) {
      text.write('From $from to $to. ');
    }
    final Object? roadKm = route['roadRouteKm'];
    if (roadKm == null) {
      text.write(
        'No road route was fetched, so the trail is read on its own: '
        '${route['recordedKm']} km recorded.',
      );
      return text.toString();
    }

    final Object? differencePercent = route['differencePercent'];
    final int percent = differencePercent is num ? differencePercent.toInt() : 0;
    text.write(
      'The shortest road route between the recorded pickup and drop-off is '
      '$roadKm km',
    );
    if (route['roadRouteMinutes'] != null) {
      text.write(' and ${route['roadRouteMinutes']} min');
    }
    text.write('; the ride recorded ${route['recordedKm']} km, ');
    text.write(
      percent > 0
          ? '$percent% longer'
          : percent < 0
          ? '${-percent}% shorter'
          : 'the same length',
    );
    text.write('. ');

    final Object? share = route['onRouteSharePercent'];
    final Object? mean = route['meanDeviationM'];
    if (share != null && mean != null) {
      text.write(
        '$share% of the trail stays within '
        '${route['onRouteThresholdM']} m of that road, '
        '$mean m off it on average',
      );
      final Object? max = route['maxDeviationM'];
      final Object? at = route['farthestPointPercent'];
      if (max != null) {
        text.write(
          ' and $max m at its farthest'
          '${at == null ? '' : ', around $at% of the ride'}',
        );
      }
      text.write('. ');
    }

    final Object? pickupGap = route['pickupGapM'];
    final Object? dropoffGap = route['dropoffGapM'];
    if (pickupGap is num && pickupGap > 0) {
      text.write(
        'The first breadcrumb is ${pickupGap.round()} m from the start of '
        'the road route',
      );
      if (dropoffGap is num && dropoffGap > 0) {
        text.write(
          ', and the last is ${dropoffGap.round()} m from its end',
        );
      }
      text.write(
        '; that is the usual gap between a GPS fix and the road centreline.',
      );
    }

    return text.toString().trim();
  }

  /// One to three sentences on when the ride happened.
  String? get timeReading {
    final Map<String, Object?> time = _time;
    if (time.isEmpty) return null;

    final Object? clock = time['localTime'];
    final Object? weekday = time['dayOfWeek'];
    final Object? dayPart = time['dayPart'];
    if (clock == null || weekday == null) return null;

    return 'The ride began at $clock on a $weekday'
        '${dayPart == null ? '' : ', in the $dayPart'}. '
        'The clock is context, not a fare input: no printed row in this '
        'matrix charges a night, weekend or peak-hour surcharge, so the hour '
        'matters only through the traffic and the visibility of the ride.';
  }
}

/// Fills in the route and time paragraphs a model would otherwise provide.
///
/// The verdict, the amounts and the statuses are untouched: only the two
/// optional readings are added, and only when the caller did not supply them.
OverchargeExplanation withTripEvidence(
  OverchargeExplanation base,
  TripEvidence? evidence,
) {
  if (evidence == null) return base;
  final String? route = base.routeReading ?? evidence.routeReading;
  final String? time = base.timeReading ?? evidence.timeReading;
  if (route == null && time == null) return base;
  return OverchargeExplanation(
    headline: base.headline,
    verdict: base.verdict,
    explanation: base.explanation,
    mostLikely: base.mostLikely,
    reasoning: base.reasoning,
    whatToCheck: base.whatToCheck,
    routeReading: route,
    timeReading: time,
    fromModel: base.fromModel,
  );
}

/// Every numeric leaf of the packet, so the narrative may cite it.
Set<double> _numbersIn(Object? value) {
  final Set<double> numbers = <double>{};
  void walk(Object? node) {
    if (node is num) {
      if (node.isFinite) numbers.add(node.toDouble());
      return;
    }
    if (node is Map) {
      for (final Object? item in node.values) {
        walk(item);
      }
      return;
    }
    if (node is Iterable) {
      for (final Object? item in node) {
        walk(item);
      }
    }
  }

  walk(value);
  return numbers;
}

double _round(double value, int decimals) {
  double factor = 1;
  for (int i = 0; i < decimals; i += 1) {
    factor *= 10;
  }
  return (value * factor).roundToDouble() / factor;
}

String _weekday(int weekday) => switch (weekday) {
  DateTime.monday => 'Monday',
  DateTime.tuesday => 'Tuesday',
  DateTime.wednesday => 'Wednesday',
  DateTime.thursday => 'Thursday',
  DateTime.friday => 'Friday',
  DateTime.saturday => 'Saturday',
  _ => 'Sunday',
};

String _dayPart(int hour) {
  if (hour >= 5 && hour < 12) return 'morning';
  if (hour >= 12 && hour < 17) return 'afternoon';
  if (hour >= 17 && hour < 21) return 'evening';
  return 'night';
}
