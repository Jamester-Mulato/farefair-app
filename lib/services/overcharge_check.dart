/// Wires a recorded [TripRecord] to the deterministic overcharge engine.
///
/// The receipt already knows which printed rows produced its amount: the fare
/// selector resolved them at record time and [TripRecord.fareRows] carries
/// their numbers. This file rebuilds the expected total from those rows and the
/// statutory discount, so the comparison is against the ordinance rather than
/// against the amount the app happened to display.
library;

import '../models/fare_reference.dart';
import '../models/trip_record.dart';
import 'fare_instrument_catalog.dart';
import 'fare_matrix_selector.dart';
import 'fare_overcharge.dart';
import 'trip_analysis.dart';

/// True when a printed overcharge comparison is possible for this trip.
///
/// Only the Cabadbaran tricycle table prints discrete fares. Every other class
/// in the app is priced by a per-kilometre LTFRB formula, which is a rate guide
/// rather than a row, so there is nothing to compare a payment against.
bool supportsOverchargeCheck(TripRecord trip) =>
    trip.vehicle.id == 'tricycle' && !trip.isPakyaw;

/// Whether the receipt is backed by a ride that actually happened.
///
/// A fare can be produced for any pair of labels — including a receipt made by
/// pressing start and stop without moving. Comparing a payment with the
/// ordinance on such a receipt would manufacture an overcharge out of nothing,
/// so the check is refused unless the recorded trail is real.
class OverchargeEvidence {
  const OverchargeEvidence._(this.canJudge, this.reason);

  const OverchargeEvidence.ok() : this._(true, null);

  const OverchargeEvidence.no(String reason) : this._(false, reason);

  final bool canJudge;

  /// Why the comparison is refused, phrased for the rider.
  final String? reason;
}

/// The evidence gate, using the same trail rules as [analyzeTripRecord]:
/// fewer than [kSparseBreadcrumbs] points, a trail that never moved, or a trail
/// covering less than 40% of the priced route all mean the receipt is not
/// evidence of a ride.
OverchargeEvidence overchargeEvidenceFor(TripRecord trip) {
  final TripAnalysisFacts facts = analyzeTripRecord(trip).facts;

  if (facts.points < kSparseBreadcrumbs) {
    return OverchargeEvidence.no(
      'This receipt has ${facts.points} GPS '
      '${facts.points == 1 ? 'point' : 'points'}, so it is not backed by a '
      'recorded ride. A fare typed onto a start-and-stop receipt is not '
      'evidence of a trip, so no overcharge verdict is shown.',
    );
  }

  if (facts.pathKm <= 0.02) {
    return OverchargeEvidence.no(
      'The recorded trail does not move (${facts.pathKm.toStringAsFixed(2)} '
      'km), so this receipt describes no ride. No overcharge verdict is shown.',
    );
  }

  if (trip.distanceKm >= 1 && facts.pathKm < trip.distanceKm * 0.4) {
    return OverchargeEvidence.no(
      'The recorded trail covers ${facts.pathKm.toStringAsFixed(2)} km against '
      'the ${trip.distanceKm.toStringAsFixed(2)} km that was priced, so it does '
      'not support this fare. No overcharge verdict is shown.',
    );
  }

  return const OverchargeEvidence.ok();
}

/// Rebuilds the printed expectation for a recorded trip.
///
/// Returns null when the trip carries no printed row, which makes the result
/// `notCovered` (or `contract` for a direct hire) rather than an overcharge.
OverchargeExpected? expectedForTrip(
  TripRecord trip,
  FareReference? reference, {
  bool driverMode = false,
}) {
  if (reference == null) return null;
  if (trip.isPakyaw) return null;
  if (trip.vehicle.id != 'tricycle') return null;
  if (trip.fareRows.isEmpty) return null;

  final List<FareRoute> tariff = reference.routesFor(driver: driverMode);
  final Map<int, FareRoute> byRow = <int, FareRoute>{
    for (final FareRoute route in tariff) route.row: route,
  };
  final List<FareRoute> picked = <FareRoute>[
    for (final int row in trip.fareRows)
      if (byRow[row] != null) byRow[row]!,
  ];
  if (picked.isEmpty) return null;
  if (picked.length != trip.fareRows.length) return null;

  final double unitRegular = picked.fold<double>(
    0,
    (double sum, FareRoute route) => sum + route.regular,
  );
  final double unitDiscounted = picked.fold<double>(
    0,
    (double sum, FareRoute route) => sum + route.discounted,
  );

  final bool discounted = trip.isDiscounted && unitDiscounted < unitRegular;
  final double unitFare = discounted ? unitDiscounted : unitRegular;
  final int seatUnits = trip.passengerCount < 1 ? 1 : trip.passengerCount;

  final bool composed = picked.length > 1;
  return OverchargeExpected(
    amount: _round(unitFare * seatUnits, 2),
    unitFare: unitFare,
    unitRegularFare: unitRegular,
    unitDiscountedFare: unitDiscounted,
    seatUnits: seatUnits,
    rowNumbers: <int>[for (final FareRoute route in picked) route.row],
    from: composed ? trip.origin : picked.first.from,
    to: composed ? trip.destination : picked.first.to,
    discounted: discounted,
    composed: composed,
  );
}

/// Every printed row of the active audience's table, expanded shape included.
List<OverchargeRow> overchargeRowsFor(
  FareReference? reference, {
  bool driverMode = false,
}) {
  if (reference == null) return const <OverchargeRow>[];
  return <OverchargeRow>[
    for (final FareRoute route in reference.routesFor(driver: driverMode))
      OverchargeRow(
        rowNumber: route.row,
        origin: route.from,
        destination: route.to,
        regular: route.regular,
        discounted: route.discounted,
        via: route.via,
      ),
  ];
}

/// Runs the comparison for a recorded trip.
///
/// [paid] is the total the passenger handed over for the whole ride, not the
/// per-head amount.
OverchargeResult checkRecordedTrip({
  required TripRecord trip,
  required double paid,
  required FareReference? reference,
  bool driverMode = false,
  double? leeway,
}) {
  final FareInstrumentProfile instrument =
      FareInstrumentCatalog.forMode(driverMode: driverMode);
  final FareMatrixSummary? matrix = reference?.matrixFor(driver: driverMode);
  final List<OverchargeRow> rows = overchargeRowsFor(
    reference,
    driverMode: driverMode,
  );
  final double discountRate = matrix == null
      ? (driverMode ? 0.1538 : 0.2)
      : matrix.discountRate;

  return assessOvercharge(
    origin: trip.origin,
    destination: trip.destination,
    passengers: trip.passengerCount,
    pakyaw: trip.isPakyaw,
    discounted: trip.isDiscounted,
    paid: paid,
    expected: expectedForTrip(trip, reference, driverMode: driverMode),
    rows: rows,
    leeway: leeway,
    discountRate: discountRate,
    distanceKm: trip.distanceKm,
    durationMinutes: trip.durationSeconds ~/ 60,
    instrumentId: instrument.id,
    instrumentTitle: instrument.shortLabel,
    instrumentEffectiveFrom: instrument.effectiveFrom,
    instrumentProvisional: instrument.provisional,
  );
}

/// The short provenance line for the receipt, e.g.
/// `S.C.O. 2020-012 · row 6 · effective 2026-07-17`.
String instrumentLine(OverchargeResult result) {
  final List<String> parts = <String>[
    result.instrumentTitle ?? FareMatrixSelector.ordinanceLabel,
  ];
  if (result.rowLabel.isNotEmpty) parts.add(result.rowLabel);
  if (result.instrumentEffectiveFrom != null) {
    parts.add('effective ${result.instrumentEffectiveFrom}');
  }
  if (result.instrumentProvisional) parts.add('provisional posting');
  return parts.join(' \u00b7 ');
}

double _round(double value, int decimals) {
  double factor = 1;
  for (int i = 0; i < decimals; i++) {
    factor *= 10;
  }
  return (value * factor).roundToDouble() / factor;
}
