import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/screens/trip_analysis_screen.dart';
import 'package:farefair/services/fare_overcharge.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/overcharge_agent.dart';
import 'package:farefair/services/trip_evidence.dart';
import 'package:farefair/services/trip_route_reference.dart';
import 'package:farefair/widgets/route_comparison_map.dart';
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

final RouteReference _reference = RouteReference(
  points: _trail,
  distanceKm: 6.85,
  durationMinutes: 18,
  source: 'Mapbox Directions (driving)',
);

TripRecord _trip({double distanceKm = 5.81, List<RoutePoint>? trail}) =>
    TripRecord(
      id: 'trip-analysis-1',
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
      timestamp: DateTime(2026, 11, 2, 20, 30),
      city: 'Cabadbaran City',
      fareBasis: 'S.C.O. 2020-012',
      fareRows: const <int>[6],
      routePoints: trail ?? _trail,
    );

typedef AgentOverride = Future<OverchargeAgentResult> Function({
  required TripRecord trip,
  required OverchargeResult result,
  required List<OverchargeRow> rows,
  TripEvidence? evidence,
  bool driverMode,
});

OverchargeAgentResult _answer(OverchargeResult result) {
  return OverchargeAgentResult(
    explanation: OverchargeExplanation(
      headline:
          'You paid \u20b110 more than the printed \u20b140, and \u20b150 is the '
          'printed fare for other places.',
      verdict: result.status,
      explanation:
          'The printed row for this pair is 40.00, and you reported paying '
          '50.00. That is a gap of 10.00, or 25 %. The same 50.00 is printed '
          'for Malico, Calamba in row 13 and for Puting Bato Centro in row 56, '
          'so the amount matches another row in the table.\n\n'
          'The trail does not look like a detour. It is shorter than the road '
          'route, which usually means part of the ride was not recorded. Your '
          'first point sits 46 m from the road and your last point 3 m from its '
          'end, so the ends line up with the printed pair.\n\n'
          'The time of day does not explain the gap. No printed row charges '
          'extra for night, weekends or rush hour.',
      routeReading:
          'The shortest road route between your first and last breadcrumb is '
          '6.85 km and 18 min. The ride recorded 5.81 km, 15 % shorter, with 40 '
          '% of the trail within 150 m of the road.',
      timeReading:
          'The ride began at 20:30 on a Monday, in the evening. No printed row '
          'charges a night or weekend surcharge.',
      mostLikely: 'matched_other_row',
      reasoning: const <String>[
        'Row 6 prints 40.00 for Bugho.',
        'Row 56 prints 50.00 for Puting Bato Centro.',
      ],
      whatToCheck: const <String>[
        'Confirm the drop-off you declared was Bugho, not only Bay-ang.',
        'Compare rows 13 and 56 with the posted schedule.',
      ],
      fromModel: true,
    ),
    model: 'test-model',
    latencyMs: 21400,
    toolTrace: const <String>[
      'find_rows_with_fare',
      'get_ranked_hypotheses',
      'get_route_evidence',
      'get_time_context',
    ],
    fromModel: true,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  TripRecord? trip,
  RouteReference? reference,
  double? paid,
  AgentOverride? agent,
}) async {
  await tester.runAsync(() => FareReferenceRepository.instance.load());
  await tester.pumpWidget(
    MaterialApp(
      home: TripAnalysisScreen(
        tripRecord: trip ?? _trip(),
        paid: paid,
        referenceOverride: reference ?? _reference,
        agentOverride: agent,
      ),
    ),
  );
  await tester.pump();
}

/// Advances the staged reveal and any chained delays.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 24; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  testWidgets('the receipt amount starts the reading without a tap', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      paid: 50,
      agent:
          ({
            required TripRecord trip,
            required OverchargeResult result,
            required List<OverchargeRow> rows,
            TripEvidence? evidence,
            bool driverMode = false,
          }) async => _answer(result),
    );

    await _settle(tester);

    expect(find.text('Analyze this ride'), findsOneWidget);
    expect(find.text('Poblacion \u2192 Bugho, Bay-Ang'), findsOneWidget);
    expect(find.text('YOUR TRAIL'), findsOneWidget);
    expect(find.text('SHORTEST ROAD'), findsOneWidget);
    expect(find.byType(RouteComparisonMap), findsNWidgets(2));
    expect(find.text('\u20b110 above the printed fare'), findsOneWidget);
    expect(find.text('Numbers checked'), findsOneWidget);
    expect(
      find.textContaining('so the amount matches another row'),
      findsOneWidget,
    );
    expect(find.text('THE ROUTE'), findsOneWidget);
    expect(find.text('Most likely cause'.toUpperCase()), findsOneWidget);
    expect(find.textContaining('Row 56'), findsWidgets);
  });

  testWidgets('typing an amount runs the model by itself', (
    WidgetTester tester,
  ) async {
    int calls = 0;
    await _pump(
      tester,
      agent:
          ({
            required TripRecord trip,
            required OverchargeResult result,
            required List<OverchargeRow> rows,
            TripEvidence? evidence,
            bool driverMode = false,
          }) async {
            calls++;
            return _answer(result);
          },
    );

    await tester.enterText(find.byType(TextField), '50');
    await tester.pump(const Duration(milliseconds: 800));
    await _settle(tester);

    expect(calls, 1);
    expect(find.text('\u20b110 above the printed fare'), findsOneWidget);
  });

  testWidgets('the cards arrive in order, not all at once', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      paid: 50,
      agent:
          ({
            required TripRecord trip,
            required OverchargeResult result,
            required List<OverchargeRow> rows,
            TripEvidence? evidence,
            bool driverMode = false,
          }) async => _answer(result),
    );

    // Straight after the first frame the verdict is not on screen yet.
    expect(find.text('\u20b110 above the printed fare'), findsNothing);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('\u20b110 above the printed fare'), findsOneWidget);

    // Let the rest of the sequence finish so no timer outlives the test.
    await _settle(tester);
  });

  testWidgets('a provider failure keeps the page and offers another try', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      paid: 50,
      agent:
          ({
            required TripRecord trip,
            required OverchargeResult result,
            required List<OverchargeRow> rows,
            TripEvidence? evidence,
            bool driverMode = false,
          }) async {
            throw const OverchargeAgentError(
              'No internet connection, so the model is unavailable.',
            );
          },
    );

    await _settle(tester);

    expect(find.text('No reading'), findsOneWidget);
    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Ask the model again'), findsOneWidget);
    // The measured panels are still there.
    expect(find.text('THE ROUTE'), findsOneWidget);
    expect(find.text('THE TIME'), findsOneWidget);
  });

  testWidgets('a start-and-stop receipt is refused by the evidence gate', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      trip: _trip(
        trail: const <RoutePoint>[
          RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
          RoutePoint(8.9836, 125.5344, recordedAtMs: 1000),
        ],
      ),
      paid: 50,
    );

    await _settle(tester);

    expect(find.text('Not enough evidence'), findsOneWidget);
    expect(find.text('\u20b110 above the printed fare'), findsNothing);
  });
}
