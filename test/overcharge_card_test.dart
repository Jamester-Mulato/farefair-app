import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/fare_overcharge.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/overcharge_agent.dart';
import 'package:farefair/services/trip_evidence.dart';
import 'package:farefair/widgets/overcharge_check_card.dart';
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
  List<int> rows = const <int>[6],
  bool pakyaw = false,
  int passengers = 1,
  List<RoutePoint> trail = _trail,
}) => TripRecord(
  id: 'trip-widget-1',
  vehicle: _tricycle,
  origin: 'Poblacion',
  destination: 'Bugho, Bay-Ang',
  distanceKm: 5.81,
  durationSeconds: 540,
  passengerCount: passengers,
  isPakyaw: pakyaw,
  isDiscounted: false,
  minCalculatedFare: 40,
  maxCalculatedFare: 40,
  timestamp: DateTime.utc(2026, 10, 20, 8),
  city: 'Cabadbaran City',
  fareBasis: 'S.C.O. 2020-012',
  fareRows: rows,
  routePoints: trail,
);

/// A recorded ride from Poblacion towards Bugho: five breadcrumbs about a
/// kilometre apart, so the trail covers most of the 5.81 km that was priced.
const List<RoutePoint> _trail = <RoutePoint>[
  RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
  RoutePoint(8.9930, 125.5320, recordedAtMs: 180000),
  RoutePoint(9.0030, 125.5300, recordedAtMs: 360000),
  RoutePoint(9.0130, 125.5270, recordedAtMs: 480000),
  RoutePoint(9.0200, 125.5250, recordedAtMs: 540000),
];

Future<void> _pump(
  WidgetTester tester,
  TripRecord trip, {
  ValueChanged<double?>? onPaidChanged,
  ValueChanged<OverchargeResult?>? onResultChanged,
  Future<OverchargeAgentResult> Function({
    required TripRecord trip,
    required OverchargeResult result,
    required List<OverchargeRow> rows,
    TripEvidence? evidence,
    bool driverMode,
  })?
  agent,
}) async {
  // The reference is a bundled asset read through the real file system, so a
  // widget test has to let that I/O finish outside the fake-async zone before
  // the card starts awaiting it.
  await tester.runAsync(
    () => FareReferenceRepository.instance.load(),
  );

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: OverchargeCheckCard(
            trip: trip,
            onPaidChanged: onPaidChanged,
            onResultChanged: onResultChanged,
            agentOverride: agent,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _checkAmount(WidgetTester tester, String amount) async {
  final Finder field = find.byType(TextField);
  await tester.ensureVisible(field);
  await tester.enterText(field, amount);
  await tester.pump();

  final Finder button = find.text('Check this fare');
  await tester.ensureVisible(button);
  await tester.pump();

  final FilledButton filled = tester.widget<FilledButton>(
    find.byType(FilledButton),
  );
  expect(
    filled.onPressed,
    isNotNull,
    reason: 'the check button must be enabled once an amount is typed',
  );

  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('asks the optional question and computes the verdict offline', (
    WidgetTester tester,
  ) async {
    double? reported;
    await _pump(tester, _trip(), onPaidChanged: (double? paid) => reported = paid);

    expect(find.text('Overcharge check'), findsOneWidget);
    expect(
      find.textContaining('Type what you actually handed the driver'),
      findsOneWidget,
    );

    await _checkAmount(tester, '50');

    expect(reported, 50);
    expect(find.text('ABOVE THE PRINTED FARE'), findsOneWidget);
    expect(find.text('₱40.00'), findsOneWidget);
    expect(find.text('₱50.00'), findsOneWidget);
    expect(find.text('₱10.00'), findsOneWidget);
    expect(
      find.textContaining('S.C.O. 2020-012 · row 6 · effective 2026-07-17'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Verdict computed on this device'),
      findsOneWidget,
    );
  });

  testWidgets('the computed verdict is reported to the receipt', (
    WidgetTester tester,
  ) async {
    OverchargeResult? reported;
    await _pump(
      tester,
      _trip(),
      onResultChanged: (OverchargeResult? result) => reported = result,
    );

    await _checkAmount(tester, '50');
    expect(reported?.status, OverchargeStatus.overcharged);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(reported, isNull);
  });

  testWidgets('a matching payment shows the compliant verdict', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _trip());
    await _checkAmount(tester, '40');

    expect(find.text('MATCHES THE PRINTED FARE'), findsOneWidget);
    expect(
      find.textContaining('inside the ₱1.00 tolerance'),
      findsOneWidget,
    );
  });

  testWidgets('a direct hire is explained, not judged', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _trip(pakyaw: true, rows: const <int>[]));

    expect(find.byType(TextField), findsNothing);
    expect(
      find.textContaining('direct hire (pakyaw)'),
      findsOneWidget,
    );
  });

  testWidgets('a receipt without a recorded ride is never judged', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _trip(trail: const <RoutePoint>[]));

    expect(find.byType(TextField), findsNothing);
    expect(find.text('Check this fare'), findsNothing);
    expect(
      find.textContaining('not backed by a recorded ride'),
      findsOneWidget,
    );
  });

  testWidgets('a model explanation replaces the wording, not the verdict', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _trip(),
      agent: ({
        required TripRecord trip,
        required OverchargeResult result,
        required List<OverchargeRow> rows,
        TripEvidence? evidence,
        bool driverMode = false,
      }) async {
        expect(result.status, OverchargeStatus.overcharged);
        return OverchargeAgentResult(
          explanation: OverchargeExplanation(
            headline: 'You paid the Puting Bato Centro fare',
            verdict: result.status,
            explanation:
                'The ordinance prints 40.00 for Bugho in row 6. The 50.00 you '
                'paid is the fare printed for Puting Bato Centro.',
            mostLikely: 'matched_other_row',
            reasoning: const <String>['Row 6 is the Bugho row.'],
            whatToCheck: const <String>['Check the sitio you alighted at.'],
            fromModel: true,
          ),
          model: 'test-model',
          latencyMs: 1200,
          toolTrace: const <String>['get_ranked_hypotheses', 'find_rows_with_fare'],
          fromModel: true,
        );
      },
    );

    await _checkAmount(tester, '50');

    expect(find.text('You paid the Puting Bato Centro fare'), findsOneWidget);
    expect(
      find.text('Explained by NVIDIA NIM · 2 tool calls · 1.2s'),
      findsOneWidget,
    );
    // The arithmetic still comes from the rule engine.
    expect(find.text('₱10.00'), findsOneWidget);
  });

  testWidgets('a provider outage keeps the rule-based answer', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _trip(),
      agent: ({
        required TripRecord trip,
        required OverchargeResult result,
        required List<OverchargeRow> rows,
        TripEvidence? evidence,
        bool driverMode = false,
      }) async {
        throw const OverchargeAgentError(
          'No internet connection, so the detailed explanation is unavailable.',
        );
      },
    );

    await _checkAmount(tester, '50');

    expect(find.text('ABOVE THE PRINTED FARE'), findsOneWidget);
    expect(
      find.textContaining('No internet connection'),
      findsOneWidget,
    );
  });

  testWidgets('clearing the amount removes the verdict', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _trip());
    await _checkAmount(tester, '50');
    expect(find.text('ABOVE THE PRINTED FARE'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('ABOVE THE PRINTED FARE'), findsNothing);
    expect(find.text('Check this fare'), findsOneWidget);
  });
}
