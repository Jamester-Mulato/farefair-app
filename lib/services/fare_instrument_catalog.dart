import '../models/trip_record.dart';

/// One fare instrument, as the rest of the app must describe it.
///
/// The catalog is the only place that names the two instruments, their dates
/// and their printed minimums. The data pack remains the source of the rows;
/// a test compares these profiles with the pack so they cannot drift.
///
/// The profiles are mutable on purpose: a published seed can replace the
/// commuter table and its tariff metadata. [applySeed] is the one entry point
/// that changes them, and [reset] restores the compiled-in defaults for tests.
class FareInstrumentProfile {
  const FareInstrumentProfile({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.effectiveFrom,
    required this.status,
    required this.provisional,
    required this.minimumRegular,
    required this.minimumDiscounted,
    required this.discountRate,
    required this.regulationMatrix,
    this.perKmBeyondPoblacion,
    this.maxCustomary = 75,
    this.voided = false,
  });

  final String id;
  final String title;
  final String shortLabel;
  final String effectiveFrom;

  /// `valid`, `posted`, `not_posted`, `pending` or `void`.
  final String status;

  /// True when the receipt is anchored on a posting rather than the instrument
  /// itself (the 2020 ordinance is read from the 17 July 2026 posting).
  final bool provisional;

  final double minimumRegular;
  final double minimumDiscounted;
  final double discountRate;

  /// The text a vehicle profile shows for this tariff.
  final String regulationMatrix;

  final double? perKmBeyondPoblacion;
  final double maxCustomary;
  final bool voided;
}

class FareInstrumentCatalog {
  const FareInstrumentCatalog._();

  static const FareInstrumentProfile _lguDefault = FareInstrumentProfile(
    id: 'cabadbaran-sco-2020-012',
    title: 'Special City Ordinance No. 2020-012',
    shortLabel: 'S.C.O. 2020-012',
    effectiveFrom: '2026-07-17',
    status: 'valid',
    provisional: true,
    minimumRegular: 9.0,
    minimumDiscounted: 7.2,
    discountRate: 0.2,
    regulationMatrix: 'Special City Ordinance No. 2020-012, as posted by the CSTMTF on 17 July 2026',
  );

  static const FareInstrumentProfile _commuterDefault = FareInstrumentProfile(
    id: 'cabadbaran-board-matrix-2026-09-24',
    title: 'CTFRB board matrix, 24 September 2026',
    shortLabel: 'CTFRB 24 Sep 2026',
    effectiveFrom: '2026-09-24',
    status: 'not_posted',
    provisional: false,
    minimumRegular: 13.0,
    minimumDiscounted: 11.0,
    discountRate: 0.1538,
    perKmBeyondPoblacion: 2.0,
    regulationMatrix:
        'CTFRB board matrix, 24 September 2026 '
        '(created by City Ordinance No. 2026-011, voided 2026-10-06)',
    voided: true,
  );

  static FareInstrumentProfile _lgu = _lguDefault;
  static FareInstrumentProfile _commuter = _commuterDefault;

  /// The ordinance-backed instrument. Hidden from the app UI, still used by
  /// the backend and by explicit legacy records.
  static FareInstrumentProfile get lgu => _lgu;

  /// The instrument the commuter app presents. A published seed can replace
  /// this profile and its routes.
  static FareInstrumentProfile get commuter => _commuter;

  /// The ordinance that created the commuter board. Voided as law; the board
  /// matrix is still the document commuters are shown.
  static const String commuterOrdinanceId = 'cabadbaran-co-2026-011';

  static FareInstrumentProfile forMode({required bool driverMode}) =>
      driverMode ? commuter : lgu;

  /// The audience is read from the receipt, matching the assessment session.
  /// A receipt without a basis defaults to the commuter instrument, because
  /// that is the only audience the app presents now.
  static FareInstrumentProfile forTrip(TripRecord trip) =>
      forMode(driverMode: trip.isCommuterMatrix ?? true);

  /// The mode whose instrument carries [id].
  static FareInstrumentProfile? byId(String id) {
    if (id == lgu.id) return lgu;
    if (id == commuter.id) return commuter;
    return null;
  }

  /// Applies a published seed to the instrument it targets.
  ///
  /// The commuter profile takes the uploaded ordinance's identity and tariff
  /// metadata; the route rows themselves are applied by
  /// `FareReferenceRepository`. Unknown fields fall back to the current
  /// profile, so an older seed cannot blank the instrument.
  static void applySeed(Map<String, Object?> seed) {
    // Seeds target the LGU ordinance test surface only. The commuter profile
    // is always the bundled 24 September 2026 board matrix.
    if ((seed['audience'] as String?) != 'lgu') return;
    const String audience = 'lgu';
    final Map<String, Object?> ordinance =
        (seed['ordinance'] as Map?)?.cast<String, Object?>() ??
        const <String, Object?>{};
    final Map<String, Object?> vehicle =
        (seed['vehicle'] as Map?)?.cast<String, Object?>() ??
        const <String, Object?>{};
    final FareInstrumentProfile base = audience == 'commuter'
        ? _commuter
        : _lgu;

    final String? ordinanceStatus = ordinance['status'] as String?;
    String status = base.status;
    if (ordinanceStatus == 'enacted' || ordinanceStatus == 'amended') {
      status = 'valid';
    } else if (ordinanceStatus == 'repealed') {
      status = 'void';
    } else if (ordinanceStatus == 'pending') {
      status = 'pending';
    }

    final String number = _text(ordinance['number'], base.shortLabel);
    final String shortLabel = audience == 'commuter'
        ? '$number · Commuter'
        : number;

    final FareInstrumentProfile updated = FareInstrumentProfile(
      id: _text(seed['instrumentId'], base.id),
      title: _text(ordinance['title'], base.title),
      shortLabel: shortLabel,
      effectiveFrom: _text(seed['effectiveFrom'], base.effectiveFrom),
      status: status,
      provisional: (seed['provisional'] as bool?) ?? base.provisional,
      minimumRegular:
          (seed['minimumRegularFare'] as num?)?.toDouble() ??
          base.minimumRegular,
      minimumDiscounted:
          (seed['minimumDiscountedFare'] as num?)?.toDouble() ??
          base.minimumDiscounted,
      discountRate:
          (seed['discountRate'] as num?)?.toDouble() ?? base.discountRate,
      regulationMatrix: _text(
        vehicle['regulationMatrix'],
        base.regulationMatrix,
      ),
      perKmBeyondPoblacion:
          (seed['perKmBeyondPoblacion'] as num?)?.toDouble() ??
          base.perKmBeyondPoblacion,
      maxCustomary:
          (vehicle['maxCustomary'] as num?)?.toDouble() ?? base.maxCustomary,
      voided: status == 'void',
    );

    if (audience == 'commuter') {
      _commuter = updated;
    } else {
      _lgu = updated;
    }
  }

  /// Restores the compiled-in profiles; used by tests and by a full reset.
  static void reset() {
    _lgu = _lguDefault;
    _commuter = _commuterDefault;
  }

  static String _text(Object? value, String fallback) {
    final String text = value is String ? value.trim() : '';
    return text.isEmpty ? fallback : text;
  }
}
