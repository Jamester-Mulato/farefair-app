/// Deterministic overcharge assessment, on the device.
///
/// This is the same comparison the backend runs
/// (`backend/src/lib/overcharge.js`), cut down to what a persisted
/// [TripRecord] and the bundled tariff pack actually contain. It is pure Dart:
/// no network, no clock, no randomness, so the same trip and the same payment
/// always produce the same verdict.
///
/// Three rules keep the answer defensible, and they are the same three the
/// backend follows:
///
/// 1. The expected amount is never the app's own estimate. It is rebuilt from
///    the printed row and the printed discount (`per-passenger fare x seat
///    units`), so the comparison cannot be circular.
/// 2. Arithmetic and classification happen here. A language model may only
///    explain the result; it cannot produce or change an amount.
/// 3. A pair the table does not print is `notCovered`, never an overcharge.
library;

/// One printed row, expanded into both travel directions.
class OverchargeRow {
  const OverchargeRow({
    required this.rowNumber,
    required this.origin,
    required this.destination,
    required this.regular,
    required this.discounted,
    this.via = '',
  });

  final int rowNumber;
  final String origin;
  final String destination;
  final double regular;
  final double discounted;
  final String via;
}

/// The amount the published matrix requires for the recorded trip.
class OverchargeExpected {
  const OverchargeExpected({
    required this.amount,
    required this.unitFare,
    required this.unitRegularFare,
    required this.unitDiscountedFare,
    required this.seatUnits,
    required this.rowNumbers,
    required this.from,
    required this.to,
    required this.discounted,
    this.composed = false,
  });

  /// Total the passenger owes: [unitFare] x [seatUnits].
  final double amount;

  /// Per-passenger amount actually charged (discounted when applicable).
  final double unitFare;

  /// Printed regular amount for one passenger.
  final double unitRegularFare;

  /// Printed discounted amount for one passenger.
  final double unitDiscountedFare;

  /// Heads charged, or the seat cap for a pakyaw hire.
  final int seatUnits;

  /// Printed rows the amount is built from. Two or three entries mean the
  /// amount is a published-ride sum, not a single row.
  final List<int> rowNumbers;

  final String from;
  final String to;

  /// True when the statutory discount produced [unitFare].
  final bool discounted;

  /// True when the amount is composed from several printed rides.
  final bool composed;

  Map<String, Object?> toJson() => <String, Object?>{
    'amount': amount,
    'unitFare': unitFare,
    'unitRegularFare': unitRegularFare,
    'unitDiscountedFare': unitDiscountedFare,
    'seatUnits': seatUnits,
    'rowNumbers': rowNumbers,
    'from': from,
    'to': to,
    'discounted': discounted,
    'composed': composed,
  };
}

/// One printed row that prints exactly the amount paid.
class OverchargeMatch {
  const OverchargeMatch({
    required this.rowNumber,
    required this.origin,
    required this.destination,
    required this.place,
    required this.fare,
    required this.sameBarangay,
  });

  final int rowNumber;
  final String origin;
  final String destination;
  final String place;
  final double fare;
  final bool sameBarangay;

  Map<String, Object?> toJson() => <String, Object?>{
    'rowNumber': rowNumber,
    'origin': origin,
    'destination': destination,
    'place': place,
    'fare': fare,
    'sameBarangay': sameBarangay,
  };
}

/// One testable explanation of the gap.
class OverchargeHypothesis {
  const OverchargeHypothesis({
    required this.code,
    required this.label,
    required this.confidence,
    required this.detail,
    this.evidence = const <String, Object?>{},
  });

  final String code;
  final String label;
  final double confidence;
  final String detail;

  /// Field path -> value, so the prose can be checked against the record.
  final Map<String, Object?> evidence;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'label': label,
    'confidence': confidence,
    'detail': detail,
    'evidence': evidence.entries
        .map(
          (MapEntry<String, Object?> entry) => <String, Object?>{
            'path': entry.key,
            'value': entry.value,
          },
        )
        .toList(),
  };
}

/// What the comparison concluded.
enum OverchargeStatus {
  compliant('compliant', 'Matches the printed fare'),
  overcharged('overcharged', 'Above the printed fare'),
  undercharged('undercharged', 'Below the printed fare'),
  notCovered('not_covered', 'No printed row'),
  contract('contract', 'Direct hire');

  const OverchargeStatus(this.code, this.label);

  final String code;
  final String label;
}

enum OverchargeSeverity {
  none('none'),
  minor('minor'),
  moderate('moderate'),
  serious('serious');

  const OverchargeSeverity(this.code);

  final String code;
}

/// Ranked, evidenced explanations. Codes are shared with the backend so a
/// result from either side can be read with the same vocabulary.
const Map<String, String> overchargeHypothesisLabels = <String, String>{
  'matched_other_row': 'Paid the fare printed for another destination',
  'matched_adjacent_sitio': 'Paid the fare printed for a neighbouring sitio',
  'matched_unit_row': 'Paid another row\u2019s per-passenger fare for each head',
  'hub_link_added': 'Added the Poblacion/terminal link fare',
  'composed_as_single_hire': 'Two printed legs charged as one direct hire',
  'discount_missed': 'Statutory discount not applied',
  'per_passenger_double': 'Group total multiplied by the passenger count',
  'solo_double': 'Solo hire charged as two passenger fares',
  'rounded_up': 'Rounded up to the next coin or five pesos',
  'surcharge_added': 'Added an amount the matrix does not print',
  'unlisted_place': 'No printed row for this pair',
  'contract_hire': 'Direct hire outside the matrix',
  'unexplained': 'No rule matched the amount',
};

/// The full deterministic packet for one payment.
class OverchargeResult {
  const OverchargeResult({
    required this.status,
    required this.severity,
    required this.expected,
    required this.paid,
    required this.perPassengerPaid,
    required this.delta,
    required this.ratio,
    required this.multipleOfExpected,
    required this.tolerance,
    required this.toleranceBasis,
    required this.passengers,
    required this.hypotheses,
    required this.matches,
    required this.allowedNumbers,
    this.instrumentId,
    this.instrumentTitle,
    this.instrumentEffectiveFrom,
    this.instrumentProvisional = false,
  });

  final OverchargeStatus status;
  final OverchargeSeverity severity;
  final OverchargeExpected? expected;
  final double paid;
  final double perPassengerPaid;

  /// Paid minus expected. Null when no printed row applies.
  final double? delta;
  final double? ratio;
  final double? multipleOfExpected;
  final double tolerance;
  final String toleranceBasis;
  final int passengers;

  final List<OverchargeHypothesis> hypotheses;
  final List<OverchargeMatch> matches;

  /// Every number a narrative is allowed to mention.
  final Set<double> allowedNumbers;

  final String? instrumentId;
  final String? instrumentTitle;
  final String? instrumentEffectiveFrom;
  final bool instrumentProvisional;

  bool get hasVerdict =>
      status == OverchargeStatus.compliant ||
      status == OverchargeStatus.overcharged ||
      status == OverchargeStatus.undercharged;

  bool get isAbove => status == OverchargeStatus.overcharged;

  /// The printed rows the expected amount came from, for the receipt line.
  String get rowLabel {
    final OverchargeExpected? value = expected;
    if (value == null) return '';
    if (value.rowNumbers.isEmpty) return '';
    if (value.rowNumbers.length == 1) return 'row ${value.rowNumbers.first}';
    return 'rows ${value.rowNumbers.join(' + ')}';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'status': status.code,
    'severity': severity.code,
    'expected': expected?.toJson(),
    'paid': <String, Object?>{
      'amount': paid,
      'perPassenger': perPassengerPaid,
    },
    'delta': delta == null
        ? null
        : <String, Object?>{
            'amount': delta,
            'ratio': ratio,
            'perPassenger': _round(delta! / passengers, 2),
            'multipleOfExpected': multipleOfExpected,
            'direction': delta! > 0
                ? 'above'
                : delta! < 0
                ? 'below'
                : 'level',
          },
    'tolerance': <String, Object?>{
      'amount': tolerance,
      'basis': toleranceBasis,
    },
    'hypotheses': hypotheses
        .map((OverchargeHypothesis row) => row.toJson())
        .toList(),
    'matches': matches.map((OverchargeMatch row) => row.toJson()).toList(),
  };
}

/// A narrative produced by the rule engine or by the model.
class OverchargeExplanation {
  const OverchargeExplanation({
    required this.headline,
    required this.verdict,
    required this.explanation,
    required this.mostLikely,
    this.reasoning = const <String>[],
    this.whatToCheck = const <String>[],
    this.routeReading,
    this.timeReading,
    this.fromModel = false,
  });

  final String headline;
  final OverchargeStatus verdict;
  final String explanation;

  /// A hypothesis code, or `none`.
  final String mostLikely;
  final List<String> reasoning;
  final List<String> whatToCheck;

  /// What the model read from the trail against the road route, when the
  /// analysis screen supplied one.
  final String? routeReading;

  /// What the model read from the time of day, when it was supplied.
  final String? timeReading;

  /// True when a language model wrote this and validation accepted it.
  final bool fromModel;
}

const double _moneyEpsilon = 0.011;
const double _defaultTolerance = 1;
const int _maxHypotheses = 6;

/// Compare one payment against the published rows.
///
/// [expected] null means the table prints no row for the pair; the status then
/// becomes [OverchargeStatus.notCovered], or [OverchargeStatus.contract] for a
/// direct hire.
OverchargeResult assessOvercharge({
  required String origin,
  required String destination,
  required int passengers,
  required bool pakyaw,
  required bool discounted,
  required double paid,
  required OverchargeExpected? expected,
  required List<OverchargeRow> rows,
  double? leeway,
  double discountRate = 0.2,
  double? distanceKm,
  int? durationMinutes,
  String? instrumentId,
  String? instrumentTitle,
  String? instrumentEffectiveFrom,
  bool instrumentProvisional = false,
}) {
  final int heads = passengers < 1 ? 1 : passengers;
  final List<OverchargeRow> expanded = _expand(rows);
  final double tolerance = (leeway != null && leeway > 0)
      ? _round(leeway, 2)
      : _defaultTolerance;
  final String toleranceBasis = (leeway != null && leeway > 0)
      ? 'fare policy leeway'
      : 'coin rounding allowance';

  final double? expectedAmount = expected?.amount;
  final OverchargeStatus status = _statusFor(
    expected: expected,
    pakyaw: pakyaw,
    paid: paid,
    tolerance: tolerance,
  );

  final double? delta = expectedAmount == null
      ? null
      : _round(paid - expectedAmount, 2);
  final double? ratio =
      (expectedAmount != null && expectedAmount > 0 && delta != null)
      ? _round(delta / expectedAmount, 4)
      : null;
  final double? multiple =
      (expectedAmount != null && expectedAmount > 0)
      ? _round(paid / expectedAmount, 3)
      : null;

  final List<OverchargeHypothesis> hypotheses =
      status == OverchargeStatus.compliant
      ? const <OverchargeHypothesis>[]
      : _buildHypotheses(
          origin: origin,
          destination: destination,
          passengers: heads,
          pakyaw: pakyaw,
          discounted: discounted,
          paid: paid,
          expected: expected,
          rows: expanded,
          delta: delta ?? 0,
          discountRate: discountRate,
        );

  final List<OverchargeMatch> matches = _findMatches(
    expanded,
    paid,
    expected,
  );

  final Set<double> allowed = _allowedNumbers(
    status: status,
    severity: _severityFor(status, delta, ratio, tolerance),
    expected: expected,
    paid: paid,
    perPassengerPaid: _round(paid / heads, 2),
    delta: delta,
    ratio: ratio,
    multiple: multiple,
    tolerance: tolerance,
    passengers: heads,
    hypotheses: hypotheses,
    rows: expanded,
    distanceKm: distanceKm,
    durationMinutes: durationMinutes,
    discountRate: discountRate,
  );

  return OverchargeResult(
    status: status,
    severity: _severityFor(status, delta, ratio, tolerance),
    expected: expected,
    paid: paid,
    perPassengerPaid: _round(paid / heads, 2),
    delta: delta,
    ratio: ratio,
    multipleOfExpected: multiple,
    tolerance: tolerance,
    toleranceBasis: toleranceBasis,
    passengers: heads,
    hypotheses: hypotheses,
    matches: matches,
    allowedNumbers: allowed,
    instrumentId: instrumentId,
    instrumentTitle: instrumentTitle,
    instrumentEffectiveFrom: instrumentEffectiveFrom,
    instrumentProvisional: instrumentProvisional,
  );
}

/// The deterministic reading, used when no model is configured and as the
/// yardstick any model narrative is measured against.
OverchargeExplanation baselineExplanation(OverchargeResult result) {
  final OverchargeExpected? expected = result.expected;

  if (!result.hasVerdict) {
    final bool contract = result.status == OverchargeStatus.contract;
    final String reason = contract
        ? 'This was recorded as a direct hire, which the matrix treats as a '
              'contract trip rather than a printed fare.'
        : 'The matrix prints no row for this origin and destination, so there '
              'is no published amount to compare against.';
    return OverchargeExplanation(
      headline: 'No published fare covers this pair',
      verdict: result.status,
      explanation:
          '$reason The payment of ${peso(result.paid)} cannot be called an '
          'overcharge or a discount on the strength of this record.',
      mostLikely: result.hypotheses.isEmpty
          ? 'unlisted_place'
          : result.hypotheses.first.code,
      reasoning: result.hypotheses
          .take(3)
          .map((OverchargeHypothesis row) => row.detail)
          .toList(),
      whatToCheck: const <String>[
        'Confirm the exact origin and destination labels used at boarding.',
        'Check whether a barangay-level row exists for either endpoint.',
      ],
    );
  }

  if (result.status == OverchargeStatus.compliant) {
    return OverchargeExplanation(
      headline: 'Payment matches the published fare',
      verdict: result.status,
      explanation:
          'The passenger paid ${peso(result.paid)} and the matrix prints '
          '${peso(expected!.amount)} for ${result.rowLabel}. The '
          '${peso(result.delta!.abs())} difference is inside the '
          '${peso(result.tolerance)} tolerance.',
      mostLikely: 'none',
      reasoning: <String>[
        '${_sentenceCase(result.rowLabel)} covers ${expected.from} \u2192 '
            '${expected.to}.',
        'The row is charged per passenger at ${peso(expected.unitFare)} for '
            '${expected.seatUnits} passenger(s).',
      ],
    );
  }

  final bool above = result.status == OverchargeStatus.overcharged;
  final OverchargeHypothesis? top = result.hypotheses.isEmpty
      ? null
      : result.hypotheses.first;

  return OverchargeExplanation(
    headline: above
        ? 'Paid ${peso(result.delta!)} above the printed fare'
        : 'Paid ${peso(result.delta!.abs())} below the printed fare',
    verdict: result.status,
    explanation:
        'The passenger paid ${peso(result.paid)} against a printed fare of '
        '${peso(expected!.amount)} for ${result.rowLabel} '
        '(${expected.from} \u2192 ${expected.to}). That is '
        '${_percent(result.ratio)} ${above ? 'above' : 'below'} the published '
        'amount.${top == null ? '' : ' ${top.detail}'}',
    mostLikely: top?.code ?? 'unexplained',
    reasoning: result.hypotheses
        .take(3)
        .map((OverchargeHypothesis row) => row.detail)
        .toList(),
    whatToCheck: _checksFor(result),
  );
}

/// Accept a model narrative only when every number in it already exists in the
/// deterministic result. Returns null and a reason when it must be discarded.
///
/// [extraNumbers] carries evidence that is real but not part of the fare
/// calculation — the recorded distance, the road-route distance, the hour of
/// the ride. The model may cite those; it may not invent others.
({OverchargeExplanation? value, String? reason}) validateExplanation(
  Object? raw,
  OverchargeResult result, {
  Set<double> extraNumbers = const <double>{},
}) {
  final List<String> problems = <String>[];
  final Map<String, Object?> value = raw is Map
      ? raw.map(
          (Object? key, Object? item) =>
              MapEntry<String, Object?>(key.toString(), item),
        )
      : <String, Object?>{};

  final String headline = _clamp(value['headline'], 200);
  final String explanation = _clamp(value['explanation'], 2400);
  if (headline.isEmpty) problems.add('headline is missing');
  if (explanation.isEmpty) problems.add('explanation is missing');

  final String mostLikely = (value['mostLikely'] ?? 'none').toString();
  final Set<String> known = <String>{
    for (final OverchargeHypothesis row in result.hypotheses) row.code,
    'none',
  };
  if (!known.contains(mostLikely)) {
    problems.add('unknown hypothesis "$mostLikely"');
  }

  final List<String> reasoning = _stringList(value['reasoning'], 240, 5);
  final List<String> whatToCheck = _stringList(value['whatToCheck'], 200, 4);
  final String? routeReading = _optionalText(value['routeReading'], 600);
  final String? timeReading = _optionalText(value['timeReading'], 600);

  final Set<double> allowed = <double>{...result.allowedNumbers, ...extraNumbers};
  for (final String block in <String>[
    headline,
    explanation,
    ...reasoning,
    ...whatToCheck,
    ?routeReading,
    ?timeReading,
  ]) {
    for (final double token in numbersIn(block)) {
      final bool ok = allowed.any(
        (double candidate) => (candidate - token).abs() <= 0.51,
      );
      if (!ok) {
        problems.add(
          'the reading cites ${_trim(token)}, which is not part of this '
          "ride's evidence",
        );
      }
    }
  }

  final Object? verdict = value['verdict'];
  if (verdict != null && verdict.toString() != result.status.code) {
    problems.add('verdict "$verdict" contradicts the computed status');
  }

  if (problems.isNotEmpty) {
    return (value: null, reason: problems.take(3).join('; '));
  }
  return (
    value: OverchargeExplanation(
      headline: headline,
      verdict: result.status,
      explanation: explanation,
      mostLikely: mostLikely,
      reasoning: reasoning,
      whatToCheck: whatToCheck,
      routeReading: routeReading,
      timeReading: timeReading,
      fromModel: true,
    ),
    reason: null,
  );
}

/// Every number in `text`, for the narrative guard.
List<double> numbersIn(String text) {
  final Iterable<RegExpMatch> found = RegExp(
    r'-?\d[\d,]*(?:\.\d+)?',
  ).allMatches(text);
  return found
      .map((RegExpMatch match) => double.tryParse(match.group(0)!.replaceAll(',', '')))
      .whereType<double>()
      .toList();
}

/// `₱10.00`, always two decimals so a peso figure is never ambiguous.
String peso(double value) => '\u20b1${value.toStringAsFixed(2)}';

// ---------------------------------------------------------------------------
// classification
// ---------------------------------------------------------------------------

OverchargeStatus _statusFor({
  required OverchargeExpected? expected,
  required bool pakyaw,
  required double paid,
  required double tolerance,
}) {
  if (expected == null) {
    return pakyaw ? OverchargeStatus.contract : OverchargeStatus.notCovered;
  }
  final double diff = paid - expected.amount;
  if (diff.abs() <= tolerance) return OverchargeStatus.compliant;
  return diff > 0 ? OverchargeStatus.overcharged : OverchargeStatus.undercharged;
}

OverchargeSeverity _severityFor(
  OverchargeStatus status,
  double? delta,
  double? ratio,
  double tolerance,
) {
  if (status != OverchargeStatus.overcharged) return OverchargeSeverity.none;
  final double gap = (delta ?? 0).abs();
  final double share = (ratio ?? 0).abs();
  if (gap <= (tolerance > 5 ? tolerance : 5) || share <= 0.1) {
    return OverchargeSeverity.minor;
  }
  if (gap <= 20 || share <= 0.25) return OverchargeSeverity.moderate;
  return OverchargeSeverity.serious;
}

// ---------------------------------------------------------------------------
// hypotheses
// ---------------------------------------------------------------------------

List<OverchargeHypothesis> _buildHypotheses({
  required String origin,
  required String destination,
  required int passengers,
  required bool pakyaw,
  required bool discounted,
  required double paid,
  required OverchargeExpected? expected,
  required List<OverchargeRow> rows,
  required double delta,
  required double discountRate,
}) {
  final List<OverchargeHypothesis> out = <OverchargeHypothesis>[];

  void push(
    String code,
    double confidence,
    String detail, {
    Map<String, Object?> evidence = const <String, Object?>{},
  }) {
    out.add(
      OverchargeHypothesis(
        code: code,
        label: overchargeHypothesisLabels[code] ?? code,
        confidence: _round(confidence, 2),
        detail: detail,
        evidence: evidence,
      ),
    );
  }

  if (expected == null) {
    if (pakyaw) {
      push(
        'contract_hire',
        0.9,
        'The trip was recorded as a direct hire, so the amount is a contract '
            '(pakyaw) price and no printed row applies.',
        evidence: <String, Object?>{'paid': paid},
      );
    } else {
      push(
        'unlisted_place',
        0.9,
        'No printed row covers this origin and destination, so the amount '
            'cannot be checked against the matrix.',
        evidence: <String, Object?>{'paid': paid},
      );
    }
    return out;
  }

  final double expectedAmount = expected.amount;
  bool sameRow(OverchargeRow row) => expected.rowNumbers.contains(row.rowNumber);
  final String expectedKey = _barangayKey(expected.to);
  bool isNeighbour(OverchargeRow row) =>
      expectedKey.isNotEmpty && _barangayKey(_placeLabel(row)) == expectedKey;

  // A bidirectional row appears twice after expansion; keep one entry per row.
  final List<OverchargeRow> rowMatches = _dedupe(
    rows.where(
      (OverchargeRow row) =>
          !sameRow(row) &&
          !_approx(row.regular, expectedAmount) &&
          (_approx(row.regular, paid) || _approx(row.discounted, paid)),
    ),
  );
  final List<OverchargeRow> neighbours = rowMatches.where(isNeighbour).toList();
  final List<OverchargeRow> elsewhere = rowMatches
      .where((OverchargeRow row) => !isNeighbour(row))
      .toList();

  // 1. The amount is exactly another printed fare. When several rows print it,
  // name them rather than picking one: the table often reuses a round amount.
  if (neighbours.isNotEmpty) {
    push(
      'matched_adjacent_sitio',
      0.92,
      'The amount paid is printed for ${_describeRows(neighbours)}, a sitio in '
          'the same barangay as ${expected.to}.',
      evidence: <String, Object?>{
        'matched.row': neighbours.first.rowNumber,
        'matched.fare': neighbours.first.regular,
        'expected.amount': expectedAmount,
      },
    );
  }
  if (elsewhere.isNotEmpty) {
    push(
      'matched_other_row',
      0.9,
      'The amount paid is printed for ${_describeRows(elsewhere)} rather than '
          '${peso(expectedAmount)} for ${expected.to}.',
      evidence: <String, Object?>{
        'matched.row': elsewhere.first.rowNumber,
        'matched.fare': elsewhere.first.regular,
        'expected.amount': expectedAmount,
      },
    );
  }

  // 2. Per-head multiplication: the right unit fare was charged for every head.
  if (passengers > 1) {
    final double unitPaid = _round(paid / passengers, 2);
    final List<OverchargeRow> unitMatches = _dedupe(
      rows.where(
        (OverchargeRow row) =>
            !sameRow(row) &&
            !_approx(row.regular, expected.unitFare) &&
            _approx(row.regular, unitPaid),
      ),
    );
    if (unitMatches.isNotEmpty) {
      final OverchargeRow row = unitMatches.first;
      push(
        'matched_unit_row',
        0.72,
        'Each passenger was charged ${peso(unitPaid)}, which is the printed '
            'fare for ${_placeLabel(row)} (row ${row.rowNumber}), not the '
            '${peso(expected.unitFare)} per head for ${expected.to}.',
        evidence: <String, Object?>{
          'paid.perPassenger': unitPaid,
          'matched.row': row.rowNumber,
          'expected.unitFare': expected.unitFare,
        },
      );
    }
  }

  // 3. A second printed row was added to the expected fare.
  final double added = _round(paid - expectedAmount, 2);
  if (added > 0) {
    final List<OverchargeRow> companions = _dedupe(
      rows.where(
        (OverchargeRow row) => !sameRow(row) && _approx(row.regular, added),
      ),
    );
    if (companions.isNotEmpty) {
      final OverchargeRow row = companions.first;
      final bool link = _mentionsCentro(row);
      push(
        link ? 'hub_link_added' : 'composed_as_single_hire',
        link ? 0.82 : 0.7,
        link
            ? 'The difference of ${peso(added)} equals row ${row.rowNumber} '
                  '(${row.origin} \u2192 ${row.destination}), the '
                  'Poblacion/terminal link fare, as if the trip needed a hub '
                  'transfer.'
            : 'The difference of ${peso(added)} equals row ${row.rowNumber} '
                  '(${_placeLabel(row)}, ${peso(row.regular)}), as if two '
                  'printed legs were charged for one direct ride.',
        evidence: <String, Object?>{
          'delta.amount': added,
          'matched.row': row.rowNumber,
          'matched.fare': row.regular,
        },
      );
    }
  }

  // 4. The discount exists in the table but was not applied.
  if (discounted &&
      expected.unitDiscountedFare < expected.unitRegularFare &&
      _approx(paid, expected.unitRegularFare * expected.seatUnits)) {
    push(
      'discount_missed',
      0.86,
      'A discount was declared and the matrix applies '
          '${peso(expected.unitDiscountedFare)} per head, but the amount paid '
          'is the undiscounted ${peso(expected.unitRegularFare)} per head.',
      evidence: <String, Object?>{
        'expected.unitRegularFare': expected.unitRegularFare,
        'expected.unitDiscountedFare': expected.unitDiscountedFare,
        'discountRate': discountRate,
      },
    );
  }

  // 5. The group total was multiplied by the passenger count.
  if (passengers > 1 &&
      _approx(paid, expectedAmount * passengers) &&
      !_approx(paid, expectedAmount)) {
    push(
      'per_passenger_double',
      0.6,
      'The amount paid is $passengers times the printed group total of '
          '${peso(expectedAmount)}, which happens when a total fare is charged '
          'again for every passenger.',
      evidence: <String, Object?>{
        'expected.amount': expectedAmount,
        'trip.passengers': passengers,
        'paid.amount': paid,
      },
    );
  }

  // 6. Solo hire charged as two passenger fares. Named and denied in the same
  // sentence: the doubling is a practice, not a clause of this ordinance.
  if (passengers == 1 && !pakyaw && _approx(paid, expectedAmount * 2)) {
    push(
      'solo_double',
      0.55,
      'The amount paid is exactly twice the printed fare of '
          '${peso(expectedAmount)}, the pattern of a solo hire charged as two '
          'passenger fares. This matrix prints no special-trip clause, so that '
          'doubling is not in the ordinance.',
      evidence: <String, Object?>{
        'expected.amount': expectedAmount,
        'paid.amount': paid,
      },
    );
  }

  // 7. Small coin rounding.
  if (added > 0 && added <= 10) {
    final bool crisp = _approx(added % 5, 0) || _approx(added % 10, 0);
    if (crisp) {
      push(
        'rounded_up',
        0.42,
        'The amount is ${peso(added)} above the printed fare and lands on a '
            'round note or coin, the usual pattern of rounding up at '
            'hand-over.',
        evidence: <String, Object?>{
          'delta.amount': added,
          'expected.amount': expectedAmount,
          'paid.amount': paid,
        },
      );
    }
  }

  // 8. An add-on the matrix does not print.
  if (added > 0 &&
      added <= 30 &&
      !out.any(
        (OverchargeHypothesis row) => row.code == 'hub_link_added',
      )) {
    push(
      'surcharge_added',
      0.3,
      'The amount is ${peso(added)} above the printed fare and does not match '
          'any other printed row, which fits a flat add-on such as a fuel or '
          'waiting charge that the matrix does not print.',
      evidence: <String, Object?>{
        'delta.amount': added,
        'expected.amount': expectedAmount,
      },
    );
  }

  if (out.isEmpty && delta != 0) {
    push(
      'unexplained',
      0.15,
      'The ${peso(delta.abs())} gap does not reproduce any printed row, '
          'combination of rows or discount, so the record alone does not '
          'explain it.',
      evidence: <String, Object?>{
        'delta.amount': delta,
        'expected.amount': expectedAmount,
        'paid.amount': paid,
      },
    );
  }

  out.sort(
    (OverchargeHypothesis a, OverchargeHypothesis b) =>
        b.confidence.compareTo(a.confidence),
  );
  return out.take(_maxHypotheses).toList();
}

List<String> _checksFor(OverchargeResult result) {
  final List<String> checks = <String>[];
  final String? top = result.hypotheses.isEmpty
      ? null
      : result.hypotheses.first.code;
  switch (top) {
    case 'matched_other_row':
    case 'matched_adjacent_sitio':
      checks.add('Confirm which sitio the passenger actually alighted at.');
    case 'hub_link_added':
      checks.add('Check whether the ride started in Poblacion or the terminal.');
    case 'composed_as_single_hire':
      checks.add('Ask whether the trip was one direct hire or two rides.');
    case 'discount_missed':
      checks.add('Check the passenger\u2019s discount eligibility and ID.');
    case 'per_passenger_double':
    case 'solo_double':
      checks.add(
        'Confirm how many passengers were on board and whether it was a solo '
        'hire.',
      );
    case 'rounded_up':
      checks.add('Check whether the exact change was available at hand-over.');
  }
  if (result.hasVerdict &&
      result.expected != null &&
      result.paid > result.expected!.amount) {
    checks.add('Show the driver ${result.rowLabel} of the published matrix.');
  }
  return checks.take(4).toList();
}

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

List<OverchargeRow> _expand(List<OverchargeRow> rows) {
  final List<OverchargeRow> expanded = <OverchargeRow>[];
  for (final OverchargeRow row in rows) {
    if (row.origin.isEmpty || row.destination.isEmpty) continue;
    expanded.add(row);
    if (row.rowNumber > 0) {
      expanded.add(
        OverchargeRow(
          rowNumber: row.rowNumber,
          origin: row.destination,
          destination: row.origin,
          regular: row.regular,
          discounted: row.discounted,
          via: row.via,
        ),
      );
    }
  }
  return expanded;
}

List<OverchargeMatch> _findMatches(
  List<OverchargeRow> rows,
  double paid,
  OverchargeExpected? expected,
) {
  final String expectedKey = expected == null
      ? ''
      : _barangayKey(expected.to);
  final List<OverchargeRow> hits = _dedupe(
    rows.where((OverchargeRow row) {
      if (expected != null && expected.rowNumbers.contains(row.rowNumber)) {
        return false;
      }
      if (expected != null && _approx(row.regular, expected.amount)) {
        return false;
      }
      return _approx(row.regular, paid) || _approx(row.discounted, paid);
    }),
  );
  return hits.take(8).map((OverchargeRow row) {
    final double fare = _approx(row.regular, paid) ? row.regular : row.discounted;
    final String key = _barangayKey(_placeLabel(row));
    return OverchargeMatch(
      rowNumber: row.rowNumber,
      origin: row.origin,
      destination: row.destination,
      place: _placeLabel(row),
      fare: fare,
      sameBarangay: key.isNotEmpty && key == expectedKey,
    );
  }).toList();
}

/// One entry per printed row, whichever direction matched.
List<OverchargeRow> _dedupe(Iterable<OverchargeRow> rows) {
  final Map<int, OverchargeRow> seen = <int, OverchargeRow>{};
  for (final OverchargeRow row in rows) {
    seen.putIfAbsent(row.rowNumber, () => row);
  }
  return seen.values.toList();
}

/// The non-hub label of a row, so a reverse match still names the sitio.
String _placeLabel(OverchargeRow row) =>
    _mentionsCentro(row) ? row.origin : row.destination;

/// Names up to three printed rows, so a round amount is not pinned to one.
String _describeRows(List<OverchargeRow> rows) {
  return rows
      .take(3)
      .map(
        (OverchargeRow row) =>
            '${_placeLabel(row)} (row ${row.rowNumber}, '
            '${peso(row.regular)})',
      )
      .join('; ');
}

bool _mentionsCentro(OverchargeRow row) {
  final String haystack = row.destination.toLowerCase();
  return haystack.contains('poblacion') || haystack.contains('terminal');
}

/// `"Bugho, Bay-Ang"` -> `"bayang"`; `"Bay-ang"` -> `"bayang"`.
String _barangayKey(String label) {
  if (label.isEmpty) return '';
  final List<String> parts = label.split(',');
  final String tail = parts.length > 1 ? parts.last : label;
  return tail.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
}

Set<double> _allowedNumbers({
  required OverchargeStatus status,
  required OverchargeSeverity severity,
  required OverchargeExpected? expected,
  required double paid,
  required double perPassengerPaid,
  required double? delta,
  required double? ratio,
  required double? multiple,
  required double tolerance,
  required int passengers,
  required List<OverchargeHypothesis> hypotheses,
  required List<OverchargeRow> rows,
  required double? distanceKm,
  required int? durationMinutes,
  required double discountRate,
}) {
  final Set<double> numbers = <double>{};

  void add(double? value) {
    if (value == null || !value.isFinite) return;
    numbers.add(value);
  }

  add(paid);
  add(perPassengerPaid);
  add(delta);
  add(ratio);
  add(multiple);
  add(tolerance);
  add(passengers.toDouble());
  add(discountRate);
  add(distanceKm);
  add(durationMinutes?.toDouble());

  if (expected != null) {
    add(expected.amount);
    add(expected.unitFare);
    add(expected.unitRegularFare);
    add(expected.unitDiscountedFare);
    add(expected.seatUnits.toDouble());
    add(expected.rowNumbers.length.toDouble());
    for (final int row in expected.rowNumbers) {
      add(row.toDouble());
    }
  }

  for (final OverchargeHypothesis row in hypotheses) {
    for (final double token in numbersIn(row.detail)) {
      add(token);
    }
    for (final Object? value in row.evidence.values) {
      if (value is num) add(value.toDouble());
    }
  }

  // Printed labels carry numbers too ("Purok 5", "Poblacion 4").
  for (final OverchargeRow row in rows) {
    for (final double token in numbersIn('${row.origin} ${row.destination}')) {
      add(token);
    }
    add(row.regular);
    add(row.discounted);
  }

  return numbers;
}

bool _approx(double a, double b) => (a - b).abs() < _moneyEpsilon;

double _round(double value, int decimals) {
  if (!value.isFinite) return 0;
  final double factor = _pow10(decimals);
  return (value * factor).roundToDouble() / factor;
}

double _pow10(int exponent) {
  double value = 1;
  for (int i = 0; i < exponent; i++) {
    value *= 10;
  }
  return value;
}

String _percent(double? ratio) {
  final double value = (ratio ?? 0).abs() * 100;
  return value >= 10
      ? '${value.toStringAsFixed(0)}%'
      : '${value.toStringAsFixed(1)}%';
}

String _clamp(Object? value, int max) {
  final String text = (value ?? '').toString().replaceAll(
    RegExp(r'\s+'),
    ' ',
  ).trim();
  if (text.length <= max) return text;
  return '${text.substring(0, max - 1)}\u2026';
}

List<String> _stringList(Object? value, int max, int limit) {
  if (value is! List) return const <String>[];
  return value
      .map((Object? item) => _clamp(item, max))
      .where((String item) => item.isNotEmpty)
      .take(limit)
      .toList();
}

String? _optionalText(Object? value, int max) {
  final String text = _clamp(value, max);
  return text.isEmpty ? null : text;
}

String _trim(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();
}

String _sentenceCase(String value) {
  if (value.isEmpty) return value;
  return '${value[0].toUpperCase()}${value.substring(1)}';
}
