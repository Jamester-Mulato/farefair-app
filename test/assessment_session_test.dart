import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/assessment_session.dart';
import 'package:farefair/services/fare_overcharge.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/overcharge_agent.dart';
import 'package:farefair/services/overcharge_check.dart';
import 'package:farefair/services/survey_mode.dart';
import 'package:farefair/services/trip_evidence.dart';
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
  String basis = 'S.C.O. 2020-012',
}) => TripRecord(
  id: 'assessment-session-1',
  vehicle: _tricycle,
  origin: origin,
  destination: destination,
  distanceKm: 5.81,
  durationSeconds: 9 * 60,
  passengerCount: 1,
  isPakyaw: false,
  isDiscounted: false,
  minCalculatedFare: 40,
  maxCalculatedFare: 40,
  timestamp: DateTime.utc(2026, 10, 20, 8),
  city: 'Cabadbaran City',
  fareBasis: basis,
  fareRows: rows,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FareReference reference;

  setUpAll(() async {
    final FareReference? loaded =
        await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull, reason: 'fare pack must load');
    reference = loaded!;
  });

  tearDown(() => SurveyModeStore.mode.value = SurveyMode.lgu);

  group('prepare', () {
    test('reproduces the direct assessment and its printed rows', () {
      final TripRecord trip = _trip();
      final AssessmentDraft draft = AssessmentSession.prepare(
        trip: trip,
        paid: 50,
        reference: reference,
      );

      final OverchargeResult expected = checkRecordedTrip(
        trip: trip,
        paid: 50,
        reference: reference,
      );

      expect(draft.driverMode, isFalse);
      expect(draft.result.status, expected.status);
      expect(draft.result.expected?.amount, 40);
      expect(draft.rows.length, reference.routes.length);
      expect(draft.rows.any((OverchargeRow row) => row.rowNumber == 6), isTrue);
      expect(draft.explanation.verdict, draft.result.status);
      expect(draft.useAgent, isFalse);
    });

    test('takes the audience from the receipt, not the picker', () {
      final TripRecord commuter = _trip(
        origin: 'Poblacion or Terminal',
        destination: 'Bayabas',
        rows: const <int>[4],
        basis: 'CTFRB 24 Sep 2026',
      );
      SurveyModeStore.mode.value = SurveyMode.lgu;

      final AssessmentDraft draft = AssessmentSession.prepare(
        trip: commuter,
        paid: 65,
        reference: reference,
      );

      expect(draft.driverMode, isTrue);
      // Commuter row 4 is P50; the LGU row 4 is P35. The receipt wins.
      expect(draft.result.expected?.amount, 50);
      final OverchargeRow row4 = draft.rows.firstWhere(
        (OverchargeRow row) => row.rowNumber == 4,
      );
      expect(row4.regular, 50);
    });
  });

  group('narrate', () {
    test('a provider failure keeps the baseline wording', () async {
      final AssessmentDraft draft = AssessmentSession.prepare(
        trip: _trip(),
        paid: 50,
        reference: reference,
        narrator: _throwingNarrator,
      );
      expect(draft.useAgent, isTrue);

      final AssessmentNarration narration = await AssessmentSession.narrate(
        trip: _trip(),
        draft: draft,
        narrator: _throwingNarrator,
      );

      expect(narration.explanation, isNull);
      expect(narration.note, 'Provider unavailable');
      expect(narration.discarded, isFalse);
      expect(narration.footer, isNull);
    });

    test('a model answer carries its prose and provenance footer', () async {
      final AssessmentDraft draft = AssessmentSession.prepare(
        trip: _trip(),
        paid: 50,
        reference: reference,
        narrator: _answeringNarrator,
      );

      final AssessmentNarration narration = await AssessmentSession.narrate(
        trip: _trip(),
        draft: draft,
        narrator: _answeringNarrator,
      );

      expect(narration.explanation?.headline, 'Model reading');
      expect(narration.discarded, isFalse);
      expect(narration.footer, contains('NVIDIA NIM'));
      expect(narration.footer, contains('2 tool calls'));
      expect(narration.footer, contains('6.2s'));
    });
  });
}

Future<OverchargeAgentResult> _throwingNarrator({
  required TripRecord trip,
  required OverchargeResult result,
  required List<OverchargeRow> rows,
  TripEvidence? evidence,
  bool driverMode = false,
}) async {
  throw const OverchargeAgentError('Provider unavailable');
}

Future<OverchargeAgentResult> _answeringNarrator({
  required TripRecord trip,
  required OverchargeResult result,
  required List<OverchargeRow> rows,
  TripEvidence? evidence,
  bool driverMode = false,
}) async {
  return OverchargeAgentResult(
    explanation: OverchargeExplanation(
      headline: 'Model reading',
      verdict: result.status,
      explanation: 'The printed row explains the gap.',
      mostLikely: 'none',
    ),
    model: 'test-model',
    latencyMs: 6200,
    toolTrace: const <String>['get_fare_row', 'get_route'],
    fromModel: true,
  );
}
