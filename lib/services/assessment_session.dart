import '../models/fare_reference.dart';
import '../models/trip_record.dart';
import 'fare_overcharge.dart';
import 'overcharge_agent.dart';
import 'overcharge_check.dart';
import 'survey_mode.dart';
import 'trip_evidence.dart';

/// The seam the narrator sits at: a replaceable explanation producer.
///
/// The session does not care whether the explanation comes from the provider,
/// a test double, or the rule-based baseline; it only needs the same inputs the
/// real agent accepts.
typedef AssessmentNarrator =
    Future<OverchargeAgentResult> Function({
      required TripRecord trip,
      required OverchargeResult result,
      required List<OverchargeRow> rows,
      TripEvidence? evidence,
      bool driverMode,
    });

/// The deterministic half of an assessment: everything that can be computed
/// without the network.
class AssessmentDraft {
  const AssessmentDraft({
    required this.result,
    required this.explanation,
    required this.rows,
    required this.driverMode,
    required this.useAgent,
  });

  final OverchargeResult result;

  /// The rule-based reading, shown immediately and kept if the narrator fails.
  final OverchargeExplanation explanation;

  /// The printed rows of the receipt's audience, for the narrator's tools.
  final List<OverchargeRow> rows;

  final bool driverMode;

  /// True when a narrator is available (provider key or an override).
  final bool useAgent;
}

/// The narrative half: the model's wording, or the reason it was not used.
class AssessmentNarration {
  const AssessmentNarration({
    this.explanation,
    this.note,
    this.footer,
    this.discarded = false,
    this.fromModel = false,
    this.toolTrace = const <String>[],
    this.latencyMs = 0,
    this.rejected,
  });

  /// Null means "keep the baseline wording" (provider error or no answer).
  final OverchargeExplanation? explanation;
  final String? note;
  final String? footer;
  final bool discarded;
  final bool fromModel;
  final List<String> toolTrace;
  final int latencyMs;
  final String? rejected;
}

/// One assessment of one recorded trip.
///
/// This is the single place that decides the audience, rebuilds the expected
/// amount, asks the narrator, and validates the answer. The receipt card and
/// the analysis screen are renderers: they call [prepare] and [narrate] and
/// draw the result, instead of rebuilding the pipeline themselves.
class AssessmentSession {
  const AssessmentSession._();

  /// The audience is a property of the receipt, not of the current picker.
  /// A legacy receipt with no basis falls back to the selected audience until
  /// the unassessable rule is adopted.
  static bool driverModeFor(TripRecord trip) =>
      trip.isCommuterMatrix ?? SurveyModeStore.mode.value.isDriver;

  /// Computes the verdict and the baseline wording. No network.
  static AssessmentDraft prepare({
    required TripRecord trip,
    required double paid,
    required FareReference? reference,
    AssessmentNarrator? narrator,
  }) {
    final bool driverMode = driverModeFor(trip);
    final OverchargeResult result = checkRecordedTrip(
      trip: trip,
      paid: paid,
      reference: reference,
      driverMode: driverMode,
    );
    return AssessmentDraft(
      result: result,
      explanation: baselineExplanation(result),
      rows: overchargeRowsFor(reference, driverMode: driverMode),
      driverMode: driverMode,
      useAgent: narrator != null || OverchargeAgent.isConfigured,
    );
  }

  /// Asks the narrator for the detailed reading.
  ///
  /// Never throws: a provider failure becomes a note, and the caller keeps the
  /// baseline wording. A rejected narrative is not an error either; it is
  /// reported through [AssessmentNarration.discarded].
  static Future<AssessmentNarration> narrate({
    required TripRecord trip,
    required AssessmentDraft draft,
    AssessmentNarrator? narrator,
    TripEvidence? evidence,
  }) async {
    final AssessmentNarrator agent = narrator ?? OverchargeAgent.explain;
    try {
      final OverchargeAgentResult answer = await agent(
        trip: trip,
        result: draft.result,
        rows: draft.rows,
        evidence: evidence,
        driverMode: draft.driverMode,
      );
      return AssessmentNarration(
        explanation: answer.explanation,
        note: answer.note,
        discarded: !answer.fromModel && answer.rejected != null,
        fromModel: answer.fromModel,
        toolTrace: answer.toolTrace,
        latencyMs: answer.latencyMs,
        rejected: answer.rejected,
        footer: answer.fromModel
            ? 'Explained by ${OverchargeAgent.providerLabel} \u00b7 '
                  '${answer.toolTrace.length} tool '
                  '${answer.toolTrace.length == 1 ? 'call' : 'calls'} \u00b7 '
                  '${(answer.latencyMs / 1000).toStringAsFixed(1)}s'
            : null,
      );
    } on OverchargeAgentError catch (error) {
      return AssessmentNarration(note: error.message);
    } catch (_) {
      return const AssessmentNarration(
        note: 'The detailed explanation is unavailable right now.',
      );
    }
  }
}
