import 'package:flutter_test/flutter_test.dart';
import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/trip_analysis.dart';
import 'package:flutter/material.dart';

const VehicleInfo _tricycle = VehicleInfo(
  category: VehicleCategory.tricycle,
  id: 'tricycle',
  name: 'Tricycle',
  tag: 'Motorized',
  description: 'Test vehicle',
  icon: Icons.electric_rickshaw,
  baseFare: 15,
  baseDistanceKm: 1,
  perKmRate: 2.5,
  minFare: 12,
  maxCustomary: 65,
  typicalCapacity: 4,
  regulationMatrix: 'Test matrix',
);

/// Four breadcrumbs roughly 250 m apart, one minute apart, over a 0.9 km
/// recorded route — the "nothing to report" shape.
TripRecord _trip({
  List<RoutePoint>? points,
  double distanceKm = 0.9,
  int durationSeconds = 180,
  bool discounted = false,
}) {
  final DateTime start = DateTime.utc(2026, 10, 1, 8);
  final List<RoutePoint> trail =
      points ??
      <RoutePoint>[
        RoutePoint(
          9.1000,
          125.5000,
          recordedAtMs: start.millisecondsSinceEpoch,
        ),
        RoutePoint(
          9.10225,
          125.5000,
          recordedAtMs: start
              .add(const Duration(minutes: 1))
              .millisecondsSinceEpoch,
        ),
        RoutePoint(
          9.10450,
          125.5000,
          recordedAtMs: start
              .add(const Duration(minutes: 2))
              .millisecondsSinceEpoch,
        ),
        RoutePoint(
          9.10675,
          125.5000,
          recordedAtMs: start
              .add(const Duration(minutes: 3))
              .millisecondsSinceEpoch,
        ),
      ];

  return TripRecord(
    id: 'trip-test-1',
    vehicle: _tricycle,
    origin: 'Poblacion',
    destination: 'Bayabas',
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    passengerCount: 2,
    isPakyaw: false,
    isDiscounted: discounted,
    minCalculatedFare: 15,
    maxCalculatedFare: 18,
    timestamp: start,
    city: 'Cabadbaran City',
    routePoints: trail,
  );
}

void main() {
  test('a clean recorded trip is clear and needs no action', () {
    final TripAnalysis analysis = analyzeTripRecord(_trip());

    expect(analysis.risk, TripRisk.clear);
    expect(analysis.action, TripAction.none);
    expect(analysis.findings, isEmpty);
    expect(analysis.engine, 'rules');
    expect(analysis.offline, isTrue);
    expect(analysis.facts.points, 4);
    expect(analysis.facts.hasTimestamps, isTrue);
    expect(analysis.facts.pathKm, greaterThan(0.7));
    expect(analysis.facts.maxGapMeters, lessThan(kGapThresholdMeters));
    expect(analysis.confidence, greaterThan(0.7));
    expect(analysis.confidence, lessThanOrEqualTo(0.9));
  });

  test('a GPS jump over 400 m is a medium finding', () {
    final DateTime start = DateTime.utc(2026, 10, 1, 8);
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(
        distanceKm: 2.4,
        points: <RoutePoint>[
          RoutePoint(
            9.1000,
            125.5000,
            recordedAtMs: start.millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1120,
            125.5120,
            recordedAtMs: start
                .add(const Duration(minutes: 3))
                .millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1240,
            125.5240,
            recordedAtMs: start
                .add(const Duration(minutes: 6))
                .millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1360,
            125.5360,
            recordedAtMs: start
                .add(const Duration(minutes: 9))
                .millisecondsSinceEpoch,
          ),
        ],
      ),
    );

    final TripFinding gap = analysis.findings.firstWhere(
      (finding) => finding.code == 'gps_gap',
    );
    expect(gap.severity, TripSeverity.medium);
    expect(analysis.risk, TripRisk.review);
    expect(analysis.action, TripAction.verifyRecord);
  });

  test('fewer than four breadcrumbs is reported as sparse', () {
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(
        points: <RoutePoint>[
          const RoutePoint(9.10, 125.50),
          const RoutePoint(9.102, 125.50),
          const RoutePoint(9.104, 125.50),
        ],
      ),
    );

    expect(
      analysis.findings.map((finding) => finding.code),
      contains('gps_sparse'),
    );
    expect(analysis.facts.hasTimestamps, isFalse);
  });

  test('a trip saved without a trail cannot be distance-checked', () {
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(points: const <RoutePoint>[]),
    );

    expect(analysis.findings.first.code, 'gps_missing');
    expect(analysis.risk, TripRisk.watch);
    expect(
      analysis.confidence,
      lessThan(analyzeTripRecord(_trip()).confidence),
    );
  });

  test('an implausible bracket speed is flagged', () {
    final DateTime start = DateTime.utc(2026, 10, 1, 8);
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(
        distanceKm: 1.2,
        points: <RoutePoint>[
          RoutePoint(
            9.1000,
            125.5000,
            recordedAtMs: start.millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1100,
            125.5000,
            recordedAtMs: start
                .add(const Duration(seconds: 30))
                .millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1200,
            125.5000,
            recordedAtMs: start
                .add(const Duration(minutes: 1))
                .millisecondsSinceEpoch,
          ),
          RoutePoint(
            9.1300,
            125.5000,
            recordedAtMs: start
                .add(const Duration(seconds: 90))
                .millisecondsSinceEpoch,
          ),
        ],
      ),
    );

    final TripFinding speed = analysis.findings.firstWhere(
      (finding) => finding.code == 'gps_speed',
    );
    expect(speed.severity, TripSeverity.high);
    expect(analysis.risk, TripRisk.serious);
    expect(analysis.action, TripAction.escalate);
  });

  test('a trail covering less than 40% of the route is short', () {
    final TripAnalysis analysis = analyzeTripRecord(_trip(distanceKm: 10));

    expect(
      analysis.findings.map((finding) => finding.code),
      contains('path_short'),
    );
  });

  test('a zigzag trail is reported as a detour', () {
    final DateTime start = DateTime.utc(2026, 10, 1, 8);
    int at(int minutes) =>
        start.add(Duration(minutes: minutes)).millisecondsSinceEpoch;
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(
        distanceKm: 1.5,
        points: <RoutePoint>[
          RoutePoint(9.1000, 125.5000, recordedAtMs: at(0)),
          RoutePoint(9.1050, 125.5000, recordedAtMs: at(2)),
          RoutePoint(9.1000, 125.5000, recordedAtMs: at(4)),
          RoutePoint(9.1050, 125.5000, recordedAtMs: at(6)),
        ],
      ),
    );

    final TripFinding detour = analysis.findings.firstWhere(
      (finding) => finding.code == 'path_detour',
    );
    expect(detour.severity, TripSeverity.medium);
    expect(analysis.facts.detourRatio, greaterThan(2.5));
  });

  test('a zero duration is reported without inventing a speed', () {
    final TripAnalysis analysis = analyzeTripRecord(_trip(durationSeconds: 0));

    expect(
      analysis.findings.map((finding) => finding.code),
      contains('duration_zero'),
    );
    expect(analysis.facts.maxSpeedKph, isNotNull);
    expect(analysis.risk, TripRisk.watch);
  });

  test('a statutory discount is informational and never raises risk', () {
    final TripAnalysis analysis = analyzeTripRecord(_trip(discounted: true));

    expect(analysis.findings.single.code, 'discount_applied');
    expect(analysis.findings.single.informational, isTrue);
    expect(analysis.risk, TripRisk.clear);
    expect(analysis.action, TripAction.none);
  });

  test('every finding cites the field it came from', () {
    final TripAnalysis analysis = analyzeTripRecord(
      _trip(points: const <RoutePoint>[], durationSeconds: 0, discounted: true),
    );

    for (final TripFinding finding in analysis.findings) {
      expect(finding.evidence, isNotEmpty, reason: finding.code);
      for (final String key in finding.evidence.keys) {
        expect(<String>[
          'points',
          'maxGapMeters',
          'gapsOver400m',
          'maxSpeedKph',
          'avgSpeedKph',
          'pathKm',
          'distanceKm',
          'detourRatio',
          'straightKm',
          'durationSeconds',
          'discount',
        ], contains(key));
      }
    }
  });

  test('breadcrumb timestamps survive JSON round-trips and older records', () {
    final RoutePoint point = RoutePoint(
      9.1,
      125.5,
      recordedAtMs: 1759305600000,
    );
    final RoutePoint decoded = RoutePoint.fromJson(point.toJson());
    expect(decoded.recordedAtMs, 1759305600000);

    final RoutePoint legacy = RoutePoint.fromJson(<String, dynamic>{
      'lat': 9.1,
      'lng': 125.5,
    });
    expect(legacy.recordedAtMs, isNull);
  });
}
