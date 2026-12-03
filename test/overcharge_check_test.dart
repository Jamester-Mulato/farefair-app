import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/fare_overcharge.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/overcharge_check.dart';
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


TripRecord _trip({
  String origin = 'Poblacion',
  String destination = 'Bugho, Bay-Ang',
  List<int> rows = const <int>[6],
  int passengers = 1,
  bool discounted = false,
  bool pakyaw = false,
  VehicleInfo vehicle = _tricycle,
  List<RoutePoint> trail = _trail,
}) => TripRecord(
  id: 'trip-test-1',
  vehicle: vehicle,
  origin: origin,
  destination: destination,
  distanceKm: 5.81,
  durationSeconds: 9 * 60,
  passengerCount: passengers,
  isPakyaw: pakyaw,
  isDiscounted: discounted,
  minCalculatedFare: 40,
  maxCalculatedFare: 40,
  timestamp: DateTime.utc(2026, 10, 20, 8),
  city: 'Cabadbaran City',
  fareBasis: 'S.C.O. 2020-012',
  fareRows: rows,
  routePoints: trail,
);

/// Five breadcrumbs about a kilometre apart — a real ride towards Bugho.
const List<RoutePoint> _trail = <RoutePoint>[
  RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
  RoutePoint(8.9930, 125.5320, recordedAtMs: 180000),
  RoutePoint(9.0030, 125.5300, recordedAtMs: 360000),
  RoutePoint(9.0130, 125.5270, recordedAtMs: 480000),
  RoutePoint(9.0200, 125.5250, recordedAtMs: 540000),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FareReference reference;

  setUpAll(() async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull, reason: 'the fare pack must load');
    reference = loaded!;
  });

  OverchargeResult check(double paid, {TripRecord? trip}) => checkRecordedTrip(
    trip: trip ?? _trip(),
    paid: paid,
    reference: reference,
  );

  group('expected amount is rebuilt from the printed row', () {
    test('a single printed row becomes the per-passenger fare', () {
      final OverchargeExpected? expected = expectedForTrip(
        _trip(),
        reference,
      );
      expect(expected, isNotNull);
      expect(expected!.amount, 40);
      expect(expected.unitRegularFare, 40);
      expect(expected.rowNumbers, <int>[6]);
      expect(expected.from, 'Poblacion or Terminal');
      expect(expected.to, 'Bugho, Bay-Ang');
      expect(expected.seatUnits, 1);
    });

    test('the row is charged once per passenger', () {
      final OverchargeExpected? expected = expectedForTrip(
        _trip(passengers: 2),
        reference,
      );
      expect(expected!.amount, 80);
      expect(expected.seatUnits, 2);
      expect(expected.unitFare, 40);
    });

    test('the statutory discount is applied when the rider selected it', () {
      final OverchargeExpected? expected = expectedForTrip(
        _trip(discounted: true),
        reference,
      );
      expect(expected!.discounted, isTrue);
      expect(expected.unitFare, 32);
      expect(expected.unitRegularFare, 40);
    });

    test('a composed quote sums its printed rows', () {
      // Bugho (row 6, 40) + Caasinan (row 9, 15) is the two-ride alternative.
      final OverchargeExpected? expected = expectedForTrip(
        _trip(rows: <int>[6, 9], destination: 'Salamanca'),
        reference,
      );
      expect(expected!.amount, 55);
      expect(expected.composed, isTrue);
      expect(expected.rowNumbers, <int>[6, 9]);
    });

    test('a direct hire has no printed expectation', () {
      expect(expectedForTrip(_trip(pakyaw: true), reference), isNull);
      expect(supportsOverchargeCheck(_trip(pakyaw: true)), isFalse);
    });


    test('a receipt with no printed row has no expectation', () {
      expect(expectedForTrip(_trip(rows: const <int>[]), reference), isNull);
    });
  });

  group('the five verdicts', () {
    test('paying the printed row is compliant', () {
      final OverchargeResult result = check(40);
      expect(result.status, OverchargeStatus.compliant);
      expect(result.severity, OverchargeSeverity.none);
      expect(result.delta, 0);
      expect(result.hypotheses, isEmpty);
    });

    test('a one-peso rounding difference is still compliant', () {
      final OverchargeResult result = check(41);
      expect(result.status, OverchargeStatus.compliant);
      expect(result.tolerance, 1);
      expect(result.toleranceBasis, 'coin rounding allowance');
    });

    test('paying another printed row is an overcharge', () {
      final OverchargeResult result = check(50);
      expect(result.status, OverchargeStatus.overcharged);
      expect(result.delta, 10);
      expect(result.ratio, 0.25);
      expect(result.severity, OverchargeSeverity.moderate);
      expect(result.hypotheses.first.code, 'matched_other_row');
      expect(result.hypotheses.first.detail, contains('Bugho, Bay-Ang'));
      // Several rows print ₱50; the comparison names them instead of picking
      // one arbitrarily.
      final List<int> rows = result.matches
          .map((OverchargeMatch match) => match.rowNumber)
          .toList();
      expect(rows, contains(56)); // Puting Bato Centro
      expect(rows.length, greaterThan(1));
    });

    test('paying a neighbouring sitio names that sitio first', () {
      final OverchargeResult result = check(35);
      final List<String> codes = result.hypotheses
          .map((OverchargeHypothesis row) => row.code)
          .toList();
      expect(codes, contains('matched_adjacent_sitio'));
      expect(result.hypotheses.first.code, 'matched_adjacent_sitio');
      expect(result.hypotheses.first.detail, contains('Bay-Ang'));
      for (final OverchargeMatch match in result.matches) {
        if (match.sameBarangay) {
          expect(match.rowNumber, isNot(6));
        }
      }
    });

    test('paying less than the printed row is undercharged, not overcharged', () {
      final OverchargeResult result = check(20);
      expect(result.status, OverchargeStatus.undercharged);
      expect(result.severity, OverchargeSeverity.none);
      expect(result.delta, -20);
    });

    test('a pair with no printed row is never called an overcharge', () {
      final OverchargeResult result = check(
        60,
        trip: _trip(rows: const <int>[], destination: 'Sitio Nowhere'),
      );
      expect(result.status, OverchargeStatus.notCovered);
      expect(result.delta, isNull);
      expect(result.hypotheses.first.code, 'unlisted_place');
    });

    test('a direct hire is a contract trip even with a printed row', () {
      final OverchargeResult result = check(200, trip: _trip(pakyaw: true));
      expect(result.status, OverchargeStatus.contract);
      expect(result.expected, isNull);
      expect(result.hypotheses.first.code, 'contract_hire');
    });
  });

  group('hypotheses name the mechanism', () {
    test('the Poblacion-to-terminal link added onto a barangay fare', () {
      final OverchargeResult result = check(
        29,
        trip: _trip(origin: 'Poblacion', destination: 'Bay-ang', rows: const <int>[5]),
      );
      expect(result.delta, 9);
      expect(result.hypotheses.first.code, 'hub_link_added');
      expect(result.hypotheses.first.evidence['delta.amount'], 9);
    });

    test('two printed legs charged as one direct hire', () {
      final OverchargeResult result = check(55);
      expect(result.status, OverchargeStatus.overcharged);
      expect(result.hypotheses.first.code, 'composed_as_single_hire');
      expect(result.hypotheses.first.evidence['matched.fare'], 15);
    });

    test('a solo hire charged as two passenger fares is named and denied', () {
      final OverchargeResult result = check(80);
      final OverchargeHypothesis? solo = result.hypotheses
          .where((OverchargeHypothesis row) => row.code == 'solo_double')
          .firstOrNull;
      expect(solo, isNotNull);
      expect(solo!.detail, contains('no special-trip clause'));
    });

    test('a group total charged again per passenger is detected', () {
      final OverchargeResult result = check(160, trip: _trip(passengers: 2));
      expect(result.expected!.amount, 80);
      expect(result.delta, 80);
      expect(
        result.hypotheses.map((OverchargeHypothesis row) => row.code),
        contains('per_passenger_double'),
      );
    });

    test('an unapplied statutory discount is reported', () {
      final OverchargeResult result = check(
        40,
        trip: _trip(discounted: true),
      );
      expect(result.expected!.amount, 32);
      expect(result.status, OverchargeStatus.overcharged);
      final OverchargeHypothesis? discount = result.hypotheses
          .where((OverchargeHypothesis row) => row.code == 'discount_missed')
          .firstOrNull;
      expect(discount, isNotNull);
      expect(discount!.detail, contains('32.00'));
      expect(discount.detail, contains('40.00'));
    });

    test('an amount that matches nothing is left unexplained, not guessed', () {
      final OverchargeResult result = check(47);
      expect(result.status, OverchargeStatus.overcharged);
      for (final OverchargeHypothesis row in result.hypotheses) {
        expect(overchargeHypothesisLabels.containsKey(row.code), isTrue);
      }
      expect(
        result.hypotheses.map((OverchargeHypothesis row) => row.code),
        anyOf(contains('rounded_up'), contains('surcharge_added')),
      );
    });
  });

  group('the rule-based explanation', () {
    test('never invents a cause', () {
      final OverchargeExplanation explanation = baselineExplanation(check(50));
      expect(explanation.headline, contains('10.00'));
      expect(explanation.verdict, OverchargeStatus.overcharged);
      expect(explanation.mostLikely, 'matched_other_row');
      expect(explanation.whatToCheck, isNotEmpty);
      expect(explanation.fromModel, isFalse);
    });

    test('says plainly when no printed row applies', () {
      final OverchargeExplanation explanation = baselineExplanation(
        check(60, trip: _trip(rows: const <int>[], destination: 'Sitio Nowhere')),
      );
      expect(explanation.headline, 'No published fare covers this pair');
      expect(explanation.whatToCheck, isNotEmpty);
    });
  });

  group('narrative validation', () {
    test('accepts prose that reuses numbers from the record', () {
      final OverchargeResult result = check(50);
      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'Paid 10.00 above the printed 40.00',
            'explanation':
                'The matrix prints 40.00 for Bugho in row 6, but the amount '
                'paid is 50.00, which is row 56.',
            'mostLikely': 'matched_other_row',
            'reasoning': <String>[
              'row 6 covers Poblacion or Terminal to Bugho, Bay-Ang',
            ],
            'whatToCheck': <String>['Confirm the drop-off sitio.'],
          }, result);
      expect(verdict.value, isNotNull, reason: verdict.reason);
      expect(verdict.value!.verdict, OverchargeStatus.overcharged);
      expect(verdict.value!.mostLikely, 'matched_other_row');
      expect(verdict.value!.fromModel, isTrue);
    });

    test('rejects a fare the model made up', () {
      final OverchargeResult result = check(50);
      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'Overcharged by 10.00',
            'explanation': 'The correct fare is 38.00 according to the ordinance.',
            'mostLikely': 'matched_other_row',
          }, result);
      expect(verdict.value, isNull);
      expect(verdict.reason, contains('38'));
    });

    test('rejects a narrative that overturns the computed verdict', () {
      final OverchargeResult result = check(50);
      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'Fare is fair',
            'explanation': 'The amount paid matches the printed row.',
            'verdict': 'compliant',
            'mostLikely': 'none',
          }, result);
      expect(verdict.value, isNull);
      expect(verdict.reason, contains('contradicts the computed status'));
    });

    test('rejects a cause code that was never proposed', () {
      final OverchargeResult result = check(50);
      final ({OverchargeExplanation? value, String? reason}) verdict =
          validateExplanation(<String, Object?>{
            'headline': 'Something happened',
            'explanation': 'The driver added a fuel surcharge.',
            'mostLikely': 'fuel_indexed_surcharge',
          }, result);
      expect(verdict.value, isNull);
      expect(verdict.reason, contains('fuel_indexed_surcharge'));
    });
  });

  group('provenance', () {
    test('the receipt line names the ordinance, the row and the posting', () {
      expect(
        instrumentLine(check(40)),
        'S.C.O. 2020-012 \u00b7 row 6 \u00b7 effective 2026-07-17 \u00b7 '
        'provisional posting',
      );
    });

    test('a composed amount names every row it is built from', () {
      final OverchargeResult result = check(
        55,
        trip: _trip(rows: <int>[6, 9], destination: 'Salamanca'),
      );
      expect(result.rowLabel, 'rows 6 + 9');
    });
  });

  group('evidence gate', () {
    test('a receipt with no recorded trail is not judged', () {
      final OverchargeEvidence evidence = overchargeEvidenceFor(
        _trip(trail: const <RoutePoint>[]),
      );
      expect(evidence.canJudge, isFalse);
      expect(evidence.reason, contains('not backed by a recorded ride'));
    });

    test('a start-and-stop trail that never moves is not judged', () {
      final OverchargeEvidence evidence = overchargeEvidenceFor(
        _trip(
          trail: const <RoutePoint>[
            RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
            RoutePoint(8.9836, 125.5344, recordedAtMs: 2000),
            RoutePoint(8.9836, 125.5344, recordedAtMs: 4000),
            RoutePoint(8.9836, 125.5344, recordedAtMs: 6000),
          ],
        ),
      );
      expect(evidence.canJudge, isFalse);
      expect(evidence.reason, contains('does not move'));
    });

    test('a trail covering less than 40% of the priced route is not judged', () {
      final OverchargeEvidence evidence = overchargeEvidenceFor(
        _trip(
          trail: const <RoutePoint>[
            RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
            RoutePoint(8.9845, 125.5340, recordedAtMs: 60000),
            RoutePoint(8.9854, 125.5336, recordedAtMs: 120000),
            RoutePoint(8.9863, 125.5332, recordedAtMs: 180000),
          ],
        ),
      );
      expect(evidence.canJudge, isFalse);
      expect(evidence.reason, contains('does not support this fare'));
    });

    test('a recorded ride is judged', () {
      expect(overchargeEvidenceFor(_trip()).canJudge, isTrue);
    });
  });
}
