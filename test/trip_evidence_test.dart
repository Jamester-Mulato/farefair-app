import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/fare_overcharge.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/overcharge_check.dart';
import 'package:farefair/services/trip_evidence.dart';
import 'package:farefair/services/trip_route_reference.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

const List<RoutePoint> _trail = <RoutePoint>[
  RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
  RoutePoint(8.9930, 125.5320, recordedAtMs: 180000),
  RoutePoint(9.0030, 125.5300, recordedAtMs: 360000),
  RoutePoint(9.0130, 125.5270, recordedAtMs: 480000),
  RoutePoint(9.0200, 125.5250, recordedAtMs: 540000),
];

TripRecord _trip({double distanceKm = 5.81, int hour = 8}) => TripRecord(
  id: 'trip-evidence-1',
  vehicle: _tricycle,
  origin: 'Poblacion',
  destination: 'Bugho, Bay-Ang',
  distanceKm: distanceKm,
  durationSeconds: 540,
  passengerCount: 1,
  isPakyaw: false,
  isDiscounted: false,
  minCalculatedFare: 40,
  maxCalculatedFare: 40,
  timestamp: DateTime.utc(2026, 11, 2, hour, 30),
  city: 'Cabadbaran City',
  fareBasis: 'S.C.O. 2020-012',
  fareRows: const <int>[6],
  routePoints: _trail,
);

final RouteReference _reference = RouteReference(
  points: _trail,
  distanceKm: 6.85,
  durationMinutes: 18,
  source: 'Mapbox Directions (driving)',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FareReference fareReference;

  setUpAll(() async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull);
    fareReference = loaded!;
  });

  TripEvidence evidence({TripRecord? trip, bool withRoute = true}) {
    final TripRecord record = trip ?? _trip();
    return buildTripEvidence(
      trip: record,
      comparison: compareRoute(
        trip: record,
        reference: withRoute ? _reference : null,
      ),
    );
  }

  group('buildTripEvidence', () {
    test('packages the route, the time and both places', () {
      final TripEvidence packet = evidence();

      final Map<String, Object?> route =
          (packet.packet['route'] as Map).cast<String, Object?>();
      expect(route['recordedKm'], 5.81);
      expect(route['roadRouteKm'], 6.85);
      expect(route['differenceKm'], closeTo(-1.04, 0.01));
      expect(route['roadRouteMinutes'], 18);
      expect(route['reading'], startsWith('Recorded 5.81 km against a 6.85 km'));
      expect(route['reading'], contains('15% shorter than the road route'));
      expect(route['onRouteThresholdM'], 150);
      expect(route['pickupGapM'], 0);
      expect(route['recordedMinutes'], 9);
      expect(route['referenceSource'], contains('Mapbox'));

      final Map<String, Object?> time =
          (packet.packet['time'] as Map).cast<String, Object?>();
      expect(time['localHour'], 8);
      expect(time['dayPart'], 'morning');
      expect(time['dayOfWeek'], 'Monday');

      final Map<String, Object?> places =
          (packet.packet['places'] as Map).cast<String, Object?>();
      final Map<String, Object?> pickup =
          (places['pickup'] as Map).cast<String, Object?>();
      expect(pickup['label'], 'Poblacion');
      expect(pickup['lat'], closeTo(8.9836, 1e-4));
      expect(pickup['lng'], closeTo(125.5344, 1e-4));
    });

    test('names the time of day from the recorded hour', () {
      expect(
        ((evidence(trip: _trip(hour: 19)).packet['time'] as Map)['dayPart']),
        'evening',
      );
      expect(
        ((evidence(trip: _trip(hour: 23)).packet['time'] as Map)['dayPart']),
        'night',
      );
      expect(
        ((evidence(trip: _trip(hour: 13)).packet['time'] as Map)['dayPart']),
        'afternoon',
      );
    });

    test('lists every number it puts in the packet', () {
      final TripEvidence packet = evidence();

      expect(packet.numbers, contains(5.81));
      expect(packet.numbers, contains(6.85));
      expect(packet.numbers, contains(8.0)); // the hour
      expect(packet.numbers, contains(8.9836));
      expect(packet.numbers, contains(125.5344));
    });

    test('omits the road route when none was fetched', () {
      final TripEvidence packet = evidence(withRoute: false);
      final Map<String, Object?> route =
          (packet.packet['route'] as Map).cast<String, Object?>();

      expect(route.containsKey('roadRouteKm'), isFalse);
      expect(route['reading'], startsWith('No road route was compared'));
    });
  });

  group('validateExplanation with route evidence', () {
    OverchargeResult check(double paid) => checkRecordedTrip(
      trip: _trip(),
      paid: paid,
      reference: fareReference,
    );

    test('a narrative may cite the road route and the hour', () {
      final OverchargeResult result = check(50);
      final TripEvidence packet = evidence();

      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'You paid more than the printed Bugho fare',
            'explanation':
                'The ordinance prints 40.00 for Bugho. The road route is 6.85 '
                'km and the ride was at 8:30 in the morning, so the hour adds '
                'nothing.',
            'routeReading': 'The trail is 5.81 km against a 6.85 km road route.',
            'timeReading': 'The 8:30 ride falls in the morning.',
            'mostLikely': 'matched_other_row',
          }, result, extraNumbers: packet.numbers);

      expect(verdict.value, isNotNull, reason: verdict.reason);
      expect(verdict.value!.routeReading, contains('6.85'));
      expect(verdict.value!.timeReading, contains('8:30'));
    });

    test('a number outside both the fare record and the evidence is rejected', () {
      final OverchargeResult result = check(50);
      final TripEvidence packet = evidence();

      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'You paid more',
            'explanation': 'The ride covered 91.4 km, which is not in the '
                'record.',
            'mostLikely': 'matched_other_row',
          }, result, extraNumbers: packet.numbers);

      expect(verdict.value, isNull);
      expect(verdict.reason, contains('91.4'));
    });

    test('without the evidence the road-route number is rejected', () {
      final OverchargeResult result = check(50);

      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'You paid more',
            'explanation': 'The road route is 68.9 km.',
            'mostLikely': 'matched_other_row',
          }, result);

      expect(verdict.value, isNull);
      expect(verdict.reason, contains('68.9'));
    });
  });
}
