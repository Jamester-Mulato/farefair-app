/// The reference route behind a recorded trip.
///
/// A receipt can only say what the ordinance charges between two places. It
/// cannot say whether the ride actually went that way. This file asks a road
/// router (Mapbox Directions, driving profile) for the shortest ordinary path
/// between the first and last breadcrumb of a recorded trail, then compares the
/// two: length, how far the trail strays, where it strays the most, how much of
/// it stays on the road, and whether the ends line up.
///
/// Nothing here prices anything. The reference distance is a diagnostic, not a
/// fare input: the amount on the receipt still comes from the printed row.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../config/mapbox_config.dart';
import '../models/trip_record.dart';

/// A road route returned by the router.
class RouteReference {
  const RouteReference({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.source,
  });

  /// The route geometry, in the same WGS84 shape as a recorded trail.
  final List<RoutePoint> points;

  final double distanceKm;
  final double durationMinutes;

  /// Where the geometry came from, for the screen footer.
  final String source;
}

/// Injected transport, so the parsing can be tested without a network.
typedef RouteFetcher = Future<String?> Function(Uri uri);

/// How the recorded path compares with the reference route.
enum RouteMatch {
  /// The ride is within 10% of the reference length.
  matches,

  /// Up to 35% longer: a detour, a stop, or a slower way round.
  longer,

  /// More than 35% longer.
  muchLonger,

  /// Much shorter than the reference: usually an incomplete trail, not a
  /// shortcut.
  shorter,

  /// No reference route could be fetched.
  unknown,
}

extension RouteMatchLabel on RouteMatch {
  String get label => switch (this) {
    RouteMatch.matches => 'Matches the road route',
    RouteMatch.longer => 'Longer than the road route',
    RouteMatch.muchLonger => 'Much longer than the road route',
    RouteMatch.shorter => 'Shorter than the road route',
    RouteMatch.unknown => 'No reference route',
  };

  String get note => switch (this) {
    RouteMatch.matches =>
      'The recorded trail is close to the length of the ordinary driving '
          'route between the same two ends.',
    RouteMatch.longer =>
      'The trail is up to 35% longer than the ordinary driving route. A '
          'detour, a stop, or a one-way system explains this.',
    RouteMatch.muchLonger =>
      'The trail is more than 35% longer than the ordinary driving route. '
          'Check whether the ride went where the fare says it did.',
    RouteMatch.shorter =>
      'The trail is much shorter than the ordinary driving route, so part of '
          'the ride may not have been recorded. A fare cannot be judged from it.',
    RouteMatch.unknown =>
      'The reference route could not be fetched, so only the recorded distance '
          'is shown.',
  };
}

/// The comparison shown on the analysis screen and handed to the model.
class RouteComparison {
  const RouteComparison({
    required this.actualKm,
    required this.straightKm,
    required this.reference,
    required this.deviationKm,
    required this.maxDeviationKm,
    required this.deviationAtFraction,
    required this.onRouteShare,
    required this.startGapKm,
    required this.endGapKm,
    required this.trailMinutes,
    required this.match,
  });

  final double actualKm;
  final double straightKm;
  final RouteReference? reference;

  /// Mean distance from the recorded trail to the reference geometry.
  final double deviationKm;

  /// The largest distance between the trail and the reference road.
  final double maxDeviationKm;

  /// Where [maxDeviationKm] happens, as a fraction of the ride (0 = pickup,
  /// 1 = drop-off).
  final double deviationAtFraction;

  /// Share of sampled trail points within 150 m of the road (0–1).
  final double onRouteShare;

  /// Distance from the first breadcrumb to the start of the road route.
  final double startGapKm;

  /// Distance from the last breadcrumb to the end of the road route.
  final double endGapKm;

  /// How long the ride itself took, in minutes.
  final double trailMinutes;

  final RouteMatch match;

  bool get hasReference => reference != null;

  double? get referenceKm => reference?.distanceKm;

  /// Recorded minus reference. Positive means the ride was longer.
  double? get extraKm =>
      reference == null ? null : actualKm - reference!.distanceKm;

  /// Positive fraction of the reference length, e.g. 0.42 for 42% longer.
  double? get extraRatio {
    final RouteReference? value = reference;
    if (value == null || value.distanceKm <= 0) return null;
    return (actualKm - value.distanceKm) / value.distanceKm;
  }

  /// Ride time over the router's own estimate. Above 1 means the ride was
  /// slower than the ordinary drive, which is normal in traffic.
  double? get durationRatio {
    final RouteReference? value = reference;
    if (value == null || value.durationMinutes <= 0 || trailMinutes <= 0) {
      return null;
    }
    return trailMinutes / value.durationMinutes;
  }

  /// A factual sentence about the ride against the shortest road route.
  ///
  /// Every number in it is also a numeric leaf of the evidence packet, so the
  /// narrative guard permits the model to repeat any of them.
  String get reading {
    final RouteReference? ref = reference;
    if (ref == null) {
      return 'No road route was compared, so the trail can only be read on '
          'its own.';
    }
    final int pct = (extraRatio! * 100).round();
    final String gap = pct == 0
        ? 'about the same length as the road route'
        : pct > 0
        ? '$pct% longer than the road route'
        : '${-pct}% shorter than the road route';
    final int meanM = (deviationKm * 1000).round();
    final int maxM = (maxDeviationKm * 1000).round();
    final int share = (onRouteShare * 100).round();
    final int at = (deviationAtFraction * 100).round();
    return 'Recorded ${_km(actualKm)} against a ${_km(ref.distanceKm)} '
        'shortest road route, $gap. The trail stays an average of $meanM m '
        'from the road ($maxM m at its farthest, around $at% of the ride) '
        'and $share% of it runs within 150 m of the route.';
  }
}

/// Asks Mapbox for the shortest driving route between two breadcrumbs.
///
/// `alternatives=true` makes the router return the fastest line plus its
/// plausible alternatives; the shortest of those is kept, which is the closest
/// thing the driving profile has to "the shortest path between these two
/// points". Returns null instead of throwing: the analysis screen must still
/// open when the phone is offline or the router refuses the token.
Future<RouteReference?> referenceRouteBetween(
  RoutePoint from,
  RoutePoint to, {
  RouteFetcher? fetch,
  Duration timeout = const Duration(seconds: 12),
  String token = mapboxAccessToken,
}) async {
  if (!from.lat.isFinite ||
      !from.lng.isFinite ||
      !to.lat.isFinite ||
      !to.lng.isFinite) {
    return null;
  }

  final Uri uri = Uri.https(
    'api.mapbox.com',
    '/directions/v5/mapbox/driving/'
    '${from.lng},${from.lat};${to.lng},${to.lat}',
    <String, String>{
      'geometries': 'geojson',
      'overview': 'full',
      'steps': 'false',
      'alternatives': 'true',
      'access_token': token,
    },
  );

  final String? body;
  try {
    body = await (fetch == null ? _httpGet(uri) : fetch(uri)).timeout(timeout);
  } on TimeoutException {
    return null;
  } on SocketException {
    return null;
  } on HandshakeException {
    return null;
  } on HttpException {
    return null;
  } catch (_) {
    return null;
  }

  return parseDirections(body);
}

/// Parses a Mapbox Directions response. Exposed so the parser can be tested
/// against a recorded payload.
///
/// When the response carries alternatives, the shortest route by distance is
/// returned, so the comparison is against the shortest ordinary path rather
/// than whatever the traffic model happened to prefer.
RouteReference? parseDirections(String? body) {
  if (body == null || body.trim().isEmpty) return null;

  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;

  final Object? routes = decoded['routes'];
  if (routes is! List || routes.isEmpty) return null;

  RouteReference? best;
  for (final Object? entry in routes) {
    final RouteReference? candidate = _routeFromJson(entry);
    if (candidate == null) continue;
    if (best == null || candidate.distanceKm < best.distanceKm) {
      best = candidate;
    }
  }
  if (best == null) return null;
  if (routes.length < 2) return best;

  return RouteReference(
    points: best.points,
    distanceKm: best.distanceKm,
    durationMinutes: best.durationMinutes,
    source: 'Mapbox Directions (driving, shortest of ${routes.length} '
        'alternatives)',
  );
}

RouteReference? _routeFromJson(Object? entry) {
  if (entry is! Map) return null;

  final double distance = _toDouble(entry['distance']);
  final double duration = _toDouble(entry['duration']);
  if (distance <= 0) return null;

  final Object? geometry = entry['geometry'];
  final List<RoutePoint> points = <RoutePoint>[];
  if (geometry is Map && geometry['coordinates'] is List) {
    for (final Object? pair in geometry['coordinates'] as List) {
      if (pair is! List || pair.length < 2) continue;
      final double lng = _toDouble(pair[0]);
      final double lat = _toDouble(pair[1]);
      if (!lat.isFinite || !lng.isFinite) continue;
      points.add(RoutePoint(lat, lng));
    }
  }
  if (points.length < 2) return null;

  return RouteReference(
    points: List<RoutePoint>.unmodifiable(points),
    distanceKm: distance / 1000,
    durationMinutes: duration.isFinite ? duration / 60 : 0,
    source: 'Mapbox Directions (driving)',
  );
}

/// Compares a recorded trip with its reference route.
RouteComparison compareRoute({
  required TripRecord trip,
  required RouteReference? reference,
}) {
  final List<RoutePoint> trail = trip.routePoints
      .where((RoutePoint p) => p.lat.isFinite && p.lng.isFinite)
      .toList(growable: false);

  final double actualKm = trip.distanceKm;
  final double straightKm = trail.length >= 2
      ? _haversineKm(trail.first, trail.last)
      : 0;
  final double trailMinutes = trip.durationSeconds <= 0
      ? 0
      : trip.durationSeconds / 60;

  if (reference == null || reference.distanceKm <= 0) {
    return RouteComparison(
      actualKm: actualKm,
      straightKm: straightKm,
      reference: null,
      deviationKm: 0,
      maxDeviationKm: 0,
      deviationAtFraction: 0,
      onRouteShare: 0,
      startGapKm: 0,
      endGapKm: 0,
      trailMinutes: trailMinutes,
      match: RouteMatch.unknown,
    );
  }

  final double ratio = actualKm / reference.distanceKm;
  final RouteMatch match = ratio > 1.35
      ? RouteMatch.muchLonger
      : ratio > 1.10
      ? RouteMatch.longer
      : ratio < 0.75
      ? RouteMatch.shorter
      : RouteMatch.matches;

  final _DeviationStats stats = _deviationStats(trail, reference.points);

  return RouteComparison(
    actualKm: actualKm,
    straightKm: straightKm,
    reference: reference,
    deviationKm: stats.meanKm,
    maxDeviationKm: stats.maxKm,
    deviationAtFraction: stats.maxAtFraction,
    onRouteShare: stats.onRouteShare,
    startGapKm: trail.isEmpty
        ? 0
        : _haversineKm(trail.first, reference.points.first),
    endGapKm: trail.isEmpty
        ? 0
        : _haversineKm(trail.last, reference.points.last),
    trailMinutes: trailMinutes,
    match: match,
  );
}

/// How far the trail strays from the reference geometry.
///
/// Distances are point-to-segment, not point-to-vertex, so a straight road with
/// few vertices is not reported as a detour. The trail is sampled to at most
/// ~48 points, which is enough to locate the worst excursion without walking
/// every breadcrumb against every road vertex.
class _DeviationStats {
  const _DeviationStats({
    required this.meanKm,
    required this.maxKm,
    required this.maxAtFraction,
    required this.onRouteShare,
  });

  final double meanKm;
  final double maxKm;
  final double maxAtFraction;
  final double onRouteShare;
}

const double _onRouteThresholdKm = 0.150;

_DeviationStats _deviationStats(
  List<RoutePoint> trail,
  List<RoutePoint> reference,
) {
  if (trail.isEmpty || reference.length < 2) {
    return const _DeviationStats(
      meanKm: 0,
      maxKm: 0,
      maxAtFraction: 0,
      onRouteShare: 0,
    );
  }

  final int stride = (trail.length / 48).ceil().clamp(1, 48);
  double total = 0;
  double maxKm = 0;
  double maxAt = 0;
  int onRoute = 0;
  int samples = 0;

  for (int i = 0; i < trail.length; i += stride) {
    final RoutePoint point = trail[i];
    double nearest = double.infinity;
    for (int j = 1; j < reference.length; j += 1) {
      final double km = _pointToSegmentKm(
        point,
        reference[j - 1],
        reference[j],
      );
      if (km < nearest) nearest = km;
    }
    if (!nearest.isFinite) nearest = 0;
    total += nearest;
    samples += 1;
    if (nearest <= _onRouteThresholdKm) onRoute += 1;
    if (nearest > maxKm) {
      maxKm = nearest;
      maxAt = trail.length <= 1 ? 0 : i / (trail.length - 1);
    }
  }

  return _DeviationStats(
    meanKm: samples == 0 ? 0 : total / samples,
    maxKm: maxKm,
    maxAtFraction: maxAt,
    onRouteShare: samples == 0 ? 0 : onRoute / samples,
  );
}

/// Distance in km from [point] to the segment [a]–[b], projected locally.
double _pointToSegmentKm(RoutePoint point, RoutePoint a, RoutePoint b) {
  const double rad = 0.017453292519943295;
  const double earthKm = 6371.0088;
  final double cosLat = math.cos(point.lat * rad);

  double x(RoutePoint q) => (q.lng - point.lng) * rad * earthKm * cosLat;
  double y(RoutePoint q) => (q.lat - point.lat) * rad * earthKm;

  final double ax = x(a);
  final double ay = y(a);
  final double dx = x(b) - ax;
  final double dy = y(b) - ay;
  final double lengthSquared = dx * dx + dy * dy;

  double t = 0;
  if (lengthSquared > 0) {
    t = (-ax * dx - ay * dy) / lengthSquared;
    t = t.clamp(0.0, 1.0);
  }
  final double px = ax + dx * t;
  final double py = ay + dy * t;
  return math.sqrt(px * px + py * py);
}

Future<String?> _httpGet(Uri uri) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
  try {
    final HttpClientRequest request = await client.getUrl(uri);
    request.headers.set('Accept', 'application/json');
    final HttpClientResponse response = await request.close();
    final String body = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    return body;
  } finally {
    client.close(force: true);
  }
}

double _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? double.nan;
}

String _km(double value) => '${value.toStringAsFixed(2)} km';

double _haversineKm(RoutePoint a, RoutePoint b) {
  const double earthKm = 6371.0088;
  const double rad = 0.017453292519943295;

  final double dLat = (b.lat - a.lat) * rad;
  final double dLng = (b.lng - a.lng) * rad;
  final double lat1 = a.lat * rad;
  final double lat2 = b.lat * rad;

  final double sinLat = math.sin(dLat / 2);
  final double sinLng = math.sin(dLng / 2);
  final double h =
      sinLat * sinLat + math.cos(lat1) * math.cos(lat2) * sinLng * sinLng;
  return 2 * earthKm * math.asin(math.sqrt(h));
}
