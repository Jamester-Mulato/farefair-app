import 'vehicle_type.dart';

/// A single WGS84 breadcrumb coordinate captured during a live trip
/// recording. Kept to a coordinate and an optional capture time (no telemetry
/// payload) so whole real-world trajectories persist compactly inside each
/// [TripRecord].
///
/// [recordedAtMs] is milliseconds since the epoch. Records written before it
/// existed simply omit it, and the on-device analyser then skips every check
/// that needs elapsed time instead of guessing one.
class RoutePoint {
  final double lat;
  final double lng;
  final int? recordedAtMs;

  const RoutePoint(this.lat, this.lng, {this.recordedAtMs});

  Map<String, Object> toJson() => <String, Object>{
    'lat': lat,
    'lng': lng,
    'recordedAtMs': ?recordedAtMs,
  };

  factory RoutePoint.fromJson(Map<String, dynamic> json) => RoutePoint(
    (json['lat'] as num).toDouble(),
    (json['lng'] as num).toDouble(),
    recordedAtMs: (json['recordedAtMs'] as num?)?.toInt(),
  );
}

List<RoutePoint> _routePointsFromJson(Map<String, Object?> json) {
  final List<RoutePoint> points = <RoutePoint>[];
  final Object? stored = json['routePoints'];
  if (stored is List) {
    for (final dynamic entry in stored) {
      if (entry is Map) {
        try {
          points.add(RoutePoint.fromJson(entry.cast<String, dynamic>()));
        } catch (_) {
          // Skip one malformed breadcrumb instead of dropping the trip.
        }
      }
    }
  }
  if (points.isNotEmpty) return points;

  // The sync wire shape stores points as [lat, lng, recordedAtMs].
  final Object? wire = json['points'];
  if (wire is List) {
    for (final dynamic entry in wire) {
      if (entry is List && entry.length >= 2) {
        final double? lat = (entry[0] as num?)?.toDouble();
        final double? lng = (entry[1] as num?)?.toDouble();
        final int? ms = entry.length > 2 ? (entry[2] as num?)?.toInt() : null;
        if (lat != null && lng != null) {
          points.add(RoutePoint(lat, lng, recordedAtMs: ms == 0 ? null : ms));
        }
      }
    }
  }
  return points;
}

class TripRecord {
  final String id;
  final VehicleInfo vehicle;
  final String origin;
  final String destination;
  final double distanceKm;
  final int durationSeconds;
  final int passengerCount;
  final bool isPakyaw;
  final bool isDiscounted;
  final double minCalculatedFare;
  final double maxCalculatedFare;
  final DateTime timestamp;
  final String city;

  /// The published schedule the quoted fare came from, chosen from the
  /// detected boundaries (e.g. "S.C.O. 2020-012" or "Butuan–Cabadbaran").
  /// Empty when the estimate came straight from the city engine.
  final String fareBasis;

  /// Printed row numbers the quoted amount was built from. One entry for a
  /// direct row, two or three for a published-ride sum. Empty when no printed
  /// row applied: a distance estimate, a direct hire, or another vehicle class.
  ///
  /// Stored rather than re-derived so the receipt can always restate the exact
  /// rows behind its amount, even after the fare pack changes.
  final List<int> fareRows;

  /// What the passenger actually handed over for the whole ride, when they
  /// chose to record it. Null means the overcharge check was skipped, which is
  /// the normal case: nothing is asked, nothing is assumed.
  final double? farePaid;

  /// True when the quoted amount was composed from two or three printed
  /// rows rather than read from a single row. Composed amounts are context,
  /// never a compliance threshold.
  final bool isComposed;

  /// Actual GPS breadcrumb trail recorded during the trip (downsampled).
  /// Empty for seeded/legacy records — those fall back to a stylized route.
  final List<RoutePoint> routePoints;

  TripRecord({
    required this.id,
    required this.vehicle,
    required this.origin,
    required this.destination,
    required this.distanceKm,
    required this.durationSeconds,
    required this.passengerCount,
    required this.isPakyaw,
    required this.isDiscounted,
    required this.minCalculatedFare,
    required this.maxCalculatedFare,
    required this.timestamp,
    required this.city,
    this.fareBasis = '',
    this.fareRows = const <int>[],
    this.farePaid,
    this.isComposed = false,
    this.routePoints = const <RoutePoint>[],
  });

  /// The same trip under a stable id, used when a legacy record predates the
  /// id field and the sync endpoint still needs a `clientTripId`.
  TripRecord withId(String nextId) => TripRecord(
    id: nextId,
    vehicle: vehicle,
    origin: origin,
    destination: destination,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    passengerCount: passengerCount,
    isPakyaw: isPakyaw,
    isDiscounted: isDiscounted,
    minCalculatedFare: minCalculatedFare,
    maxCalculatedFare: maxCalculatedFare,
    timestamp: timestamp,
    city: city,
    fareBasis: fareBasis,
    fareRows: fareRows,
    farePaid: farePaid,
    isComposed: isComposed,
    routePoints: routePoints,
  );

  /// The same trip with the amount the passenger says they paid attached.
  TripRecord withFarePaid(double? paid) => TripRecord(
    id: id,
    vehicle: vehicle,
    origin: origin,
    destination: destination,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    passengerCount: passengerCount,
    isPakyaw: isPakyaw,
    isDiscounted: isDiscounted,
    minCalculatedFare: minCalculatedFare,
    maxCalculatedFare: maxCalculatedFare,
    timestamp: timestamp,
    city: city,
    fareBasis: fareBasis,
    fareRows: fareRows,
    farePaid: paid,
    isComposed: isComposed,
    routePoints: routePoints,
  );

  /// True when this record was priced with the Commuter board matrix, false
  /// for the LGU ordinance, null when the record predates the basis field.
  bool? get isCommuterMatrix {
    final String basis = fareBasis.toLowerCase();
    if (basis.contains('commuter') ||
        basis.contains('ctfrb') ||
        basis.contains('board')) {
      return true;
    }
    if (basis.contains('s.c.o') || basis.contains('2020')) return false;
    return null;
  }

  /// Serializes the record for on-device history persistence. The vehicle is
  /// stored by id and resolved back through [VehicleInfo.getById]; every other
  /// field round-trips literally.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'vehicleId': vehicle.id,
    'origin': origin,
    'destination': destination,
    'distanceKm': distanceKm,
    'durationSeconds': durationSeconds,
    'passengerCount': passengerCount,
    'isPakyaw': isPakyaw,
    'isDiscounted': isDiscounted,
    'minCalculatedFare': minCalculatedFare,
    'maxCalculatedFare': maxCalculatedFare,
    'timestamp': timestamp.toIso8601String(),
    'city': city,
    'fareBasis': fareBasis,
    'fareRows': fareRows,
    'farePaid': farePaid,
    'isComposed': isComposed,
    'routePoints': <Map<String, Object>>[
      for (final RoutePoint point in routePoints) point.toJson(),
    ],
  };

  factory TripRecord.fromJson(Map<String, Object?> json) => TripRecord(
    // Older builds and the sync outbox use the wire names (`clientTripId`,
    // `passengers`, `fareMin`, `recordedAt`, `points`). Accept both shapes so
    // an in-place update can read the records the previous app left behind.
    id: (json['id'] as String?) ?? (json['clientTripId'] as String?) ?? '',
    vehicle: VehicleInfo.getById((json['vehicleId'] as String?) ?? 'tricycle'),
    origin: (json['origin'] as String?) ?? '',
    destination: (json['destination'] as String?) ?? '',
    distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
    durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    passengerCount:
        (json['passengerCount'] as num?)?.toInt() ??
        (json['passengers'] as num?)?.toInt() ??
        1,
    isPakyaw: (json['isPakyaw'] as bool?) ?? false,
    isDiscounted:
        (json['isDiscounted'] as bool?) ??
        (json['discounted'] as bool?) ??
        false,
    minCalculatedFare:
        (json['minCalculatedFare'] as num?)?.toDouble() ??
        (json['fareMin'] as num?)?.toDouble() ??
        0,
    maxCalculatedFare:
        (json['maxCalculatedFare'] as num?)?.toDouble() ??
        (json['fareMax'] as num?)?.toDouble() ??
        0,
    timestamp:
        DateTime.tryParse(
          (json['timestamp'] as String?) ??
              (json['recordedAt'] as String?) ??
              '',
        ) ??
        DateTime.now(),
    city: (json['city'] as String?) ?? (json['cityId'] as String?) ?? '',
    fareBasis: (json['fareBasis'] as String?) ?? '',
    fareRows: <int>[
      for (final dynamic row
          in (json['fareRows'] as List<dynamic>? ?? const []))
        (row as num).toInt(),
    ],
    farePaid: (json['farePaid'] as num?)?.toDouble(),
    isComposed: (json['isComposed'] as bool?) ?? false,
    routePoints: _routePointsFromJson(json),
  );

  String get formattedDuration {
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;
    if (minutes == 0) {
      return '$seconds secs';
    }
    return '$minutes mins $seconds secs';
  }

  String get fareRangeString {
    return '₱${minCalculatedFare.toStringAsFixed(0)} – ₱${maxCalculatedFare.toStringAsFixed(0)}';
  }
}
