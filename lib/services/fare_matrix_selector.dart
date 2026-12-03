import '../models/fare_reference.dart';
import 'fare_instrument_catalog.dart';
import 'place_gazetteer.dart';
import 'service_area_locator.dart';

/// Which published schedule governs a fare, chosen only from the detected
/// boundaries, the vehicle class and the bundled tariff pack. Nothing here is
/// estimated: every amount is a row the LGU or the LTFRB already printed.
enum FareMatrixKind {
  /// Cabadbaran's closed tricycle table, S.C.O. 2020-012.
  cityOrdinance,

  /// An end of the ride sits outside the area the vehicle may serve.
  blocked,
}

/// Which end of the ride a printed place option would resolve.
enum FareEnd { pickup, dropoff }

/// How the quoted amount was obtained from the schedule.
enum FareFallback {
  /// A single printed row covers the pair.
  none,

  /// The table prints no row for two spokes, so the amount is the sum of the
  /// two published rides through one hub. It is the rider's published
  /// alternative, not a claim that a direct hire travels through the hub.
  twoRide,

  /// The two spokes are priced from different hubs, so the published route
  /// also needs the printed Poblacion ↔ Terminal row between them.
  multiRide,
}

/// One printed place the rider can declare for an end the GPS only located to
/// its barangay.
///
/// A barangay can contain several printed row endpoints (Bay-ang prints
/// `Bay-ang`, `Bugho`, `Bung-Aw` and `Dal-As`). The polygon cannot tell them
/// apart, and the matrix has no per-kilometre rule to split the difference, so
/// the rider picks the printed label and the selector quotes that row.
class FarePlaceOption {
  const FarePlaceOption({
    required this.placeId,
    required this.label,
    required this.regular,
    required this.discounted,
    required this.row,
    required this.printedFrom,
    required this.printedTo,
    required this.isBareBarangay,
  });

  /// `MatrixPlace.id`, or `barangay:<slug>` when the row prints the whole
  /// barangay (Bay-ang's ₱20 row is the clearest case).
  final String placeId;

  /// The label exactly as the ordinance prints it.
  final String label;

  final double regular;
  final double? discounted;

  /// Printed row number the option resolves to.
  final int row;
  final String printedFrom;
  final String printedTo;

  /// True when the label is the bare barangay rather than a sitio inside it.
  final bool isBareBarangay;

  double amountFor({required bool forDiscounted}) =>
      forDiscounted ? (discounted ?? regular) : regular;
}

/// The schedule selected for one ride, with its printed amount when the pack
/// carries an exact row for the detected pair.
class FareMatrixChoice {
  const FareMatrixChoice({
    required this.kind,
    required this.label,
    required this.note,
    this.sourceId = '',
    this.regular,
    this.discounted,
    this.fallback = FareFallback.none,
    this.basisRows = const <int>[],
  });

  final FareMatrixKind kind;

  /// Short name for the receipt chip and the live HUD.
  final String label;

  /// One sentence naming the printed row or the reason no row applies.
  final String note;

  /// Instrument or corridor id behind [label].
  final String sourceId;

  /// Printed per-passenger amounts, null when the schedule is a rate guide
  /// (a per-kilometre formula the city engine already applies).
  final double? regular;
  final double? discounted;

  /// How the amount was obtained. [FareFallback.twoRide] marks a sum of two
  /// published rows, which the UI must never present as a single printed row.
  final FareFallback fallback;

  /// Printed row numbers the amount is built from. One entry for a direct row,
  /// two for a two-ride sum.
  final List<int> basisRows;

  /// True when the amount is composed from published rows rather than a row
  /// printed for the pair itself.
  bool get isDerived => fallback != FareFallback.none;

  bool get hasPrintedFare => regular != null;

  /// The printed amount for a regular or discounted passenger.
  double? amountFor({required bool forDiscounted}) =>
      forDiscounted ? (discounted ?? regular) : regular;

  static const FareMatrixChoice blocked = FareMatrixChoice(
    kind: FareMatrixKind.blocked,
    label: 'Outside licensed area',
    note:
        'No published matrix covers a point outside the area this vehicle may '
        'serve, so no fare is quoted.',
  );
}

/// Picks the matrix a detected trip must be priced against.
///
/// * tricycle -> Cabadbaran S.C.O. 2020-012 (closed per-route table)
/// * jeepney, multicab, modern PUJ, UV Express, provincial bus
///     - both ends in one LGU  -> that LGU's LTFRB guide rate
///     - ends in two LGUs      -> the printed intercity corridor row when the
///                                pack carries one, otherwise the same guide
///                                rate at the recorded distance
class FareMatrixSelector {
  const FareMatrixSelector._();

  /// Short name of the city ordinance the tricycle tariff comes from.
  static String get ordinanceLabel => FareInstrumentCatalog.lgu.shortLabel;

  /// Short name and id of the driver-facing board matrix.
  static String get boardMatrixLabel =>
      FareInstrumentCatalog.commuter.shortLabel;
  static String get boardMatrixSourceId =>
      FareInstrumentCatalog.commuter.id;

  static FareMatrixChoice choose({
    required TripServiceArea scope,
    required String vehicleId,
    required FareReference? reference,
    bool driverMode = false,
  }) {
    if (!scope.canPrice) return FareMatrixChoice.blocked;
    return _cityOrdinance(scope, reference, driverMode: driverMode);
  }

  // ── Tricycle: the closed per-route table ─────────────────────────────
  //
  // Rows are matched on place identity, never on label text. Each end of the
  // ride is first resolved to a printed place (`terminal`, `mahaba_centro`, …)
  // or, when no coordinate covers the fix, to a bare COD-AB barangay. A row is
  // a two-ended pair: a bidirectional row also matches with its ends swapped,
  // which is how the table prices the trip back from a sitio.
  //
  // The origin is matched loosely (a place also counts as its barangay and, in
  // the Poblacion cluster, as Poblacion) because the ordinance only prints hub
  // origins. The destination is matched strictly: a place must hit its own
  // printed row, and only an unresolved barangay falls back to "any row that
  // ends in that barangay". That asymmetry is what stops a terminal-only row
  // from pricing a Poblacion pickup.
  static FareMatrixChoice _cityOrdinance(
    TripServiceArea scope,
    FareReference? reference, {
    required bool driverMode,
  }) {
    final bool driver =
        driverMode && reference != null && reference.driverRoutes.isNotEmpty;
    final List<FareRoute> routes =
        reference?.routesFor(driver: driver) ?? const <FareRoute>[];
    final String label = driver ? boardMatrixLabel : ordinanceLabel;
    final String sourceId =
        driver ? boardMatrixSourceId : FareInstrumentCatalog.lgu.id;
    final String noun = driver
        ? 'The 24 September 2026 CTFRB board matrix'
        : 'Special City Ordinance No. 2020-012';
    final String note = '$noun prices tricycle rides from '
        'Poblacion or the Land Transport Terminal to each barangay.';
    final ServiceArea? from = scope.pickup;
    final ServiceArea? to = scope.dropoff;
    final PlaceGazetteer gazetteer = PlaceGazetteer.instance;
    if (reference == null ||
        from == null ||
        to == null ||
        !gazetteer.isLoaded) {
      return FareMatrixChoice(
        kind: FareMatrixKind.cityOrdinance,
        label: label,
        sourceId: sourceId,
        note: note,
      );
    }

    final _PlaceEnd origin = _PlaceEnd.of(from, gazetteer);
    final _PlaceEnd destination = _PlaceEnd.of(to, gazetteer);

    // Same place: the printed minimum applies (row 1 inside Poblacion, row 2
    // between Poblacion and the terminal).
    if (origin.isExact &&
        destination.isExact &&
        origin.isSinglePlaceIdentity &&
        destination.isSinglePlaceIdentity &&
        origin.identity.containsAll(destination.identity) &&
        destination.identity.containsAll(origin.identity)) {
      final FareRoute? row = _samePlaceRow(
        origin.identity.first,
        routes,
        gazetteer,
      );
      if (row != null) {
        return FareMatrixChoice(
          kind: FareMatrixKind.cityOrdinance,
          label: label,
          sourceId: sourceId,
          regular: row.regular,
          discounted: row.discounted,
          basisRows: <int>[row.row],
          note: 'Row ${row.row}: ${row.from} → ${row.to}.',
        );
      }
    }

    // Two barangay-wide readings in the same rural barangay: the table only
    // prints Poblacion/terminal origins, so no row names that pair. This runs
    // before the row search because a bare barangay end would otherwise borrow
    // an intra-barangay row printed for a sitio (Calamba → Crossing).
    if (origin.isBarangayWide &&
        destination.isBarangayWide &&
        _sameRuralBarangay(origin, destination)) {
      return _withinBarangay(origin, label: label, noun: noun);
    }

    final Map<int, _RowHit> hits = _hits(
      origin: origin,
      destination: destination,
      routes: routes,
      gazetteer: gazetteer,
    );

    if (hits.isNotEmpty) {
      final Set<double> amounts = <double>{
        for (final _RowHit hit in hits.values) hit.route.regular,
      };
      if (amounts.length == 1) {
        final FareRoute row = _orderedHits(hits.values).first.route;
        return FareMatrixChoice(
          kind: FareMatrixKind.cityOrdinance,
          label: label,
          sourceId: sourceId,
          regular: row.regular,
          discounted: row.discounted,
          basisRows: <int>[row.row],
          note: 'Row ${row.row}: ${row.from} → ${row.to}.',
        );
      }

      final List<double> sorted = amounts.toList()..sort();
      return FareMatrixChoice(
        kind: FareMatrixKind.cityOrdinance,
        label: label,
        sourceId: sourceId,
        note:
            '$noun prints ${amounts.length} fares for '
            '${origin.name} → ${destination.name} '
            '(₱${sorted.first.toStringAsFixed(0)}–₱${sorted.last.toStringAsFixed(0)}); '
            'the sitio decides which applies.',
      );
    }

    // A trip inside one rural barangay is never composed from hub rows. The
    // only printed intra-barangay row (row 14, Calamba → Crossing) already
    // matched above when it applies.
    if (_sameRuralBarangay(origin, destination)) {
      return _withinBarangay(origin, label: label, noun: noun);
    }

    // Two spokes with no direct row: the table prices each spoke from the hub,
    // so the rider's published alternative is two rides through it. The sum is
    // not a claim that a direct hire travels through the hub; that hire is a
    // contract (pakyaw) trip.
    final FareMatrixChoice? twoRide = _twoRide(
      origin: origin,
      destination: destination,
      routes: routes,
      gazetteer: gazetteer,
      sourceId: sourceId,
      noun: noun,
    );
    if (twoRide != null) return twoRide;

    return FareMatrixChoice(
      kind: FareMatrixKind.cityOrdinance,
      label: label,
      sourceId: sourceId,
      note:
          '$noun prints no row for ${origin.name} → '
          '${destination.name}; it prices each barangay from Poblacion or '
          'the terminal.',
    );
  }

  /// True when both ends sit in the same barangay outside the Poblacion
  /// cluster, which the ordinance never prints as a pair.
  static bool _sameRuralBarangay(_PlaceEnd a, _PlaceEnd b) {
    final String? name = a.barangay;
    return name != null && name == b.barangay && !name.startsWith('Poblacion ');
  }

  /// The note for an intra-barangay trip: the table prints no such pair.
  static FareMatrixChoice _withinBarangay(
    _PlaceEnd origin, {
    required String label,
    required String noun,
  }) {
    return FareMatrixChoice(
      kind: FareMatrixKind.cityOrdinance,
      label: label,
      note:
          'Both points fall inside ${origin.barangay}; $noun prints '
          'no fare for a trip within one barangay.',
    );
  }

  /// The published ride sum for a spoke → spoke pair, or null when no hub leg
  /// can be read from the table.
  ///
  /// A leg is the row that prices its spoke from Poblacion or the terminal.
  /// Both legs must resolve to exactly one printed amount: a bare barangay
  /// that prints several sitio fares is ambiguous, and the sitio decides, so
  /// no total is quoted. When both spokes share a hub the journey is two
  /// rides; when they only meet through the printed Poblacion ↔ Terminal row
  /// it is three, and that row is part of the sum.
  static FareMatrixChoice? _twoRide({
    required _PlaceEnd origin,
    required _PlaceEnd destination,
    required List<FareRoute> routes,
    required PlaceGazetteer gazetteer,
    required String sourceId,
    required String noun,
  }) {
    if (!origin.isSpoke || !destination.isSpoke) return null;

    final Map<String, _LegProbe> from = <String, _LegProbe>{
      for (final String hub in _PlaceEnd.hubTokens)
        hub: _legProbe(origin, hub, routes, gazetteer),
    };
    final Map<String, _LegProbe> to = <String, _LegProbe>{
      for (final String hub in _PlaceEnd.hubTokens)
        hub: _legProbe(destination, hub, routes, gazetteer),
    };

    final Set<double> fromAmounts = _amountsOf(from);
    final Set<double> toAmounts = _amountsOf(to);
    if (fromAmounts.length > 1 || toAmounts.length > 1) {
      final bool originAmbiguous = fromAmounts.length > 1;
      final _PlaceEnd end = originAmbiguous ? origin : destination;
      final Set<double> amounts = originAmbiguous ? fromAmounts : toAmounts;
      final List<double> sorted = amounts.toList()..sort();
      return FareMatrixChoice(
        kind: FareMatrixKind.cityOrdinance,
        label: sourceId == boardMatrixSourceId
            ? boardMatrixLabel
            : ordinanceLabel,
        sourceId: sourceId,
        note:
            '$noun prints ${amounts.length} fares for '
            'Poblacion or the terminal → ${end.name} '
            '(₱${sorted.first.toStringAsFixed(0)}–₱${sorted.last.toStringAsFixed(0)}); '
            'the sitio decides which applies, so no two-ride total is quoted '
            'for ${origin.name} → ${destination.name}.',
      );
    }
    if (fromAmounts.isEmpty || toAmounts.isEmpty) return null;

    // One hub serves both spokes: the rider needs two rides.
    for (final String hub in _PlaceEnd.hubTokens) {
      final _LegProbe fromLeg = from[hub]!;
      final _LegProbe toLeg = to[hub]!;
      if (fromLeg.isSingle && toLeg.isSingle) {
        return _rideSum(
          origin: origin,
          destination: destination,
          legs: <FareRoute>[fromLeg.row!, toLeg.row!],
          label: '2 rides',
          fallback: FareFallback.twoRide,
          sourceId: sourceId,
        );
      }
    }

    // The spokes are priced from different hubs: the printed route is A → its
    // hub, the ₱9 Poblacion ↔ Terminal row, then the other hub → B.
    final String? fromHub = _singleHub(from);
    final String? toHub = _singleHub(to);
    final FareRoute? link = _hubLink(routes, gazetteer);
    if (fromHub != null && toHub != null && fromHub != toHub && link != null) {
      return _rideSum(
        origin: origin,
        destination: destination,
        legs: <FareRoute>[from[fromHub]!.row!, link, to[toHub]!.row!],
        label: '3 rides',
        fallback: FareFallback.multiRide,
        sourceId: sourceId,
      );
    }
    return null;
  }

  static Set<double> _amountsOf(Map<String, _LegProbe> probes) => <double>{
    for (final _LegProbe probe in probes.values) ...probe.amounts,
  };

  /// The only hub that prices a spoke, or null when none or both do.
  static String? _singleHub(Map<String, _LegProbe> probes) {
    String? found;
    for (final MapEntry<String, _LegProbe> entry in probes.entries) {
      if (!entry.value.isSingle) continue;
      if (found != null) return null;
      found = entry.key;
    }
    return found;
  }

  /// The printed row that links the two hubs (row 2, ₱9 both ways).
  static FareRoute? _hubLink(List<FareRoute> routes, PlaceGazetteer gazetteer) {
    for (final FareRoute route in routes) {
      final PrintedPlace from = gazetteer.resolvePrinted(route.from);
      final PrintedPlace to = gazetteer.resolvePrinted(route.to);
      final bool links =
          (from.tokens.contains('poblacion') &&
              to.tokens.contains('terminal')) ||
          (from.tokens.contains('terminal') && to.tokens.contains('poblacion'));
      if (links) return route;
    }
    return null;
  }

  /// Builds a composed choice and its auditable row breakdown.
  static FareMatrixChoice _rideSum({
    required _PlaceEnd origin,
    required _PlaceEnd destination,
    required List<FareRoute> legs,
    required String label,
    required FareFallback fallback,
    String sourceId = 'cabadbaran-sco-2020-012',
  }) {
    final double regular = legs.fold<double>(
      0,
      (double sum, FareRoute route) => sum + route.regular,
    );
    final double discounted = legs.fold<double>(
      0,
      (double sum, FareRoute route) => sum + route.discounted,
    );
    final String breakdown = legs
        .map(
          (FareRoute route) =>
              'Row ${route.row} (₱${route.regular.toStringAsFixed(0)})',
        )
        .join(' + ');

    return FareMatrixChoice(
      kind: FareMatrixKind.cityOrdinance,
      label: label,
      sourceId: sourceId,
      regular: regular,
      discounted: discounted,
      fallback: fallback,
      basisRows: <int>[for (final FareRoute route in legs) route.row],
      note:
          'No row prints ${origin.name} → ${destination.name}. Published '
          'alternative: $label through Poblacion or the terminal — '
          '$breakdown = ₱${regular.toStringAsFixed(0)}. A direct hire is a '
          'contract (pakyaw) trip, priced by agreement.',
    );
  }

  /// The hub fare for one spoke from one printed hub.
  ///
  /// Rows printed `Poblacion or Terminal` match both, terminal-only rows
  /// (Mahaba Centro, Puting Bato Centro) match only the terminal, and
  /// Poblacion-only rows (Bay-ang) match only Poblacion.
  static _LegProbe _legProbe(
    _PlaceEnd spoke,
    String hub,
    List<FareRoute> routes,
    PlaceGazetteer gazetteer,
  ) {
    final Map<int, _RowHit> hits = _hits(
      origin: _PlaceEnd.hub(hub),
      destination: spoke,
      routes: routes,
      gazetteer: gazetteer,
    );
    return _LegProbe(
      amounts: <double>{
        for (final _RowHit hit in hits.values) hit.route.regular,
      },
      rows: _orderedHits(hits.values),
    );
  }

  /// Every printed place the rider can declare for one ambiguous end.
  ///
  /// The end must be known only to its barangay (or already declared). Each
  /// candidate is run through the same row matcher as [choose], and kept only
  /// when it resolves to exactly one printed amount. That keeps the picker and
  /// the quote on one code path: picking an option is the same computation as
  /// a GPS fix that had resolved to that place.
  static List<FarePlaceOption> optionsFor({
    required TripServiceArea scope,
    required FareEnd end,
    required FareReference? reference,
  }) {
    if (!scope.isComplete || reference == null) {
      return const <FarePlaceOption>[];
    }
    final PlaceGazetteer gazetteer = PlaceGazetteer.instance;
    if (!gazetteer.isLoaded) return const <FarePlaceOption>[];

    final _PlaceEnd origin = _PlaceEnd.of(scope.pickup!, gazetteer);
    final _PlaceEnd destination = _PlaceEnd.of(scope.dropoff!, gazetteer);
    final _PlaceEnd target = end == FareEnd.pickup ? origin : destination;

    // A place the GPS itself resolved needs no picker; only a barangay-wide
    // reading (or a previous choice the rider wants to change) is ambiguous.
    if (target.isExact && !target.isDeclared) {
      return const <FarePlaceOption>[];
    }
    final String? barangay = target.barangay;
    if (barangay == null) return const <FarePlaceOption>[];

    final String bareToken = gazetteer.barangayTokens(barangay).first;
    final PrintedPlace printedBare = gazetteer.resolvePrinted(barangay);
    final List<_PlaceEnd> candidates = <_PlaceEnd>[
      if (printedBare.tokens.contains(bareToken))
        _PlaceEnd.declaredBarangay(barangay, gazetteer),
      for (final MatrixPlace place in gazetteer.places)
        if (!place.isCluster && place.barangay == barangay)
          _PlaceEnd.declaredPlace(place),
    ];

    final Map<String, FarePlaceOption> options = <String, FarePlaceOption>{};
    for (final _PlaceEnd candidate in candidates) {
      final Map<int, _RowHit> hits = _hits(
        origin: end == FareEnd.pickup ? candidate : origin,
        destination: end == FareEnd.dropoff ? candidate : destination,
        routes: reference.routes,
        gazetteer: gazetteer,
      );
      final Set<double> amounts = <double>{
        for (final _RowHit hit in hits.values) hit.route.regular,
      };
      if (amounts.length != 1) continue;
      final List<_RowHit> ordered = _orderedHits(hits.values);
      if (ordered.isEmpty) continue;
      final _RowHit best = ordered.first;
      final String placeId = candidate.identity.first;
      options[placeId] = FarePlaceOption(
        placeId: placeId,
        label: candidate.name,
        regular: best.route.regular,
        discounted: best.route.discounted,
        row: best.route.row,
        printedFrom: best.route.from,
        printedTo: best.route.to,
        isBareBarangay: candidate.isBareBarangay,
      );
    }

    final List<FarePlaceOption> sorted = options.values.toList()
      ..sort((FarePlaceOption a, FarePlaceOption b) {
        final int byFare = a.regular.compareTo(b.regular);
        return byFare != 0 ? byFare : a.row.compareTo(b.row);
      });
    return List<FarePlaceOption>.unmodifiable(sorted);
  }

  /// Enumerates the printed rows that cover one origin/destination pair.
  ///
  /// A row is two-ended: a bidirectional row also matches with its ends
  /// swapped. Two weak (barangay-only) matches are never allowed to compose a
  /// fare; at least one end must be an exact printed place.
  static Map<int, _RowHit> _hits({
    required _PlaceEnd origin,
    required _PlaceEnd destination,
    required List<FareRoute> routes,
    required PlaceGazetteer gazetteer,
  }) {
    final Map<String, PrintedPlace> printed = <String, PrintedPlace>{};
    PrintedPlace resolve(String label) =>
        printed.putIfAbsent(label, () => gazetteer.resolvePrinted(label));

    final Map<int, _RowHit> hits = <int, _RowHit>{};
    for (final FareRoute route in routes) {
      for (final bool reversed
          in route.bidirectional
              ? const <bool>[false, true]
              : const <bool>[false]) {
        final PrintedPlace originSide = resolve(
          reversed ? route.to : route.from,
        );
        final PrintedPlace destinationSide = resolve(
          reversed ? route.from : route.to,
        );
        if (originSide.isEmpty || destinationSide.isEmpty) continue;
        final _EndMatch originMatch = origin.matchOrigin(originSide);
        if (originMatch == _EndMatch.none) continue;
        final _EndMatch destinationMatch = destination.matchDestination(
          destinationSide,
        );
        if (destinationMatch == _EndMatch.none) continue;
        if (originMatch == _EndMatch.weak &&
            destinationMatch == _EndMatch.weak) {
          continue;
        }
        final bool originStrong = originMatch == _EndMatch.strong;
        final bool destinationStrong = destinationMatch == _EndMatch.strong;
        final _RowHit? existing = hits[route.row];
        if (existing == null) {
          hits[route.row] = _RowHit(route, originStrong, destinationStrong);
        } else if ((originStrong && !existing.originStrong) ||
            (destinationStrong && !existing.destinationStrong)) {
          hits[route.row] = _RowHit(route, originStrong, destinationStrong);
        }
      }
    }

    // A place with its own printed row never borrows a row printed for its
    // barangay. Bugho is in Bay-ang, but a Bugho ride takes Bugho's ₱40 row,
    // not Bay-ang's ₱20 one. The barangay row survives only when nothing more
    // specific matched at that end — which is how "CALAMBA → Crossing" still
    // prices a pickup anywhere in Calamba.
    if (origin.isExact && hits.values.any((_RowHit h) => h.originStrong)) {
      hits.removeWhere((int _, _RowHit h) => !h.originStrong);
    }
    if (destination.isExact &&
        hits.values.any((_RowHit h) => h.destinationStrong)) {
      hits.removeWhere((int _, _RowHit h) => !h.destinationStrong);
    }
    return hits;
  }

  /// Strong side first, then the lowest printed row number.
  static List<_RowHit> _orderedHits(Iterable<_RowHit> hits) {
    return hits.toList()..sort((_RowHit a, _RowHit b) {
      if (a.destinationStrong != b.destinationStrong) {
        return a.destinationStrong ? -1 : 1;
      }
      if (a.originStrong != b.originStrong) {
        return a.originStrong ? -1 : 1;
      }
      return a.route.row.compareTo(b.route.row);
    });
  }

  /// The printed row that prices a trip starting and ending at [placeId].
  static FareRoute? _samePlaceRow(
    String placeId,
    List<FareRoute> routes,
    PlaceGazetteer gazetteer,
  ) {
    for (final FareRoute route in routes) {
      final PrintedPlace fromSide = gazetteer.resolvePrinted(route.from);
      final PrintedPlace toSide = gazetteer.resolvePrinted(route.to);
      final bool fromHasPlace = fromSide.tokens.contains(placeId);
      final bool toHasPlace = toSide.tokens.contains(placeId);
      final bool fromHub = fromSide.tokens.contains('poblacion');
      final bool toHub = toSide.tokens.contains('poblacion');
      if (placeId == 'poblacion') {
        if (fromHasPlace && toHasPlace) return route;
        continue;
      }
      if ((fromHasPlace && toHub) || (toHasPlace && fromHub)) return route;
    }
    return null;
  }

}

/// How strongly one end of a trip matches one end of a printed row.
enum _EndMatch {
  /// The printed place is not this point.
  none,

  /// The point is only known to barangay level, and the printed place lies in
  /// that barangay.
  weak,

  /// The printed place identity is exactly this point's identity.
  strong,
}

/// One end of a ride, expressed as the place identities the matrix rows use.
class _PlaceEnd {
  const _PlaceEnd({
    required this.name,
    required this.identity,
    required this.scope,
    required this.barangay,
    required this.isExact,
    required this.isBare,
    this.isDeclared = false,
    this.isBareBarangay = false,
  });

  /// Rider-facing name: the printed place label, or the barangay.
  final String name;

  /// Tokens that identify the point exactly. Used when the point is a row's
  /// destination, so only the printed place it resolved to can match.
  final Set<String> identity;

  /// [identity] widened for origin matching: the place's barangay is also
  /// accepted, and a Poblacion barangay also counts as Poblacion. The
  /// ordinance prints only hub origins, so this is what keeps
  /// "Poblacion or Terminal → X" reachable from a sitio.
  final Set<String> scope;

  /// Barangay whose polygon contains the point; null for the Poblacion
  /// cluster, whose rows are printed as "Poblacion" rather than a barangay.
  final String? barangay;

  /// True when the point resolved to a printed place (`terminal`, …).
  final bool isExact;

  /// True when only the COD-AB polygon resolved.
  final bool isBare;

  /// True when the rider declared this end with the printed-place picker.
  final bool isDeclared;

  /// True when [identity] is `barangay:<slug>` — the row prints the barangay
  /// itself (Bay-ang's ₱20 row), not a sitio inside it.
  final bool isBareBarangay;

  /// Whether this end names only a barangay, detected or declared.
  bool get isBarangayWide => isBare || isBareBarangay;

  /// True when [identity] is exactly one printed place (not a barangay token).
  bool get isSinglePlaceIdentity => identity.length == 1 && !isBareBarangay;

  /// True when the end is a barangay the ordinance reaches from the hub and
  /// that is not itself a hub. Such an end has a printed hub fare but no
  /// printed row to another spoke.
  bool get isSpoke {
    final String? name = barangay;
    return name != null &&
        !name.startsWith('Poblacion ') &&
        !scope.contains('poblacion') &&
        !scope.contains('terminal');
  }

  /// The two labels the ordinance prints as origins.
  static const List<String> hubTokens = <String>['poblacion', 'terminal'];

  factory _PlaceEnd.of(ServiceArea area, PlaceGazetteer gazetteer) {
    final String? declared = area.declaredPlaceId;
    if (declared != null) {
      if (declared.startsWith('barangay:')) {
        final String name =
            gazetteer.barangayNameForToken(declared) ?? area.name;
        return _PlaceEnd.declaredBarangay(name, gazetteer);
      }
      final MatrixPlace? chosen = gazetteer.placeById(declared);
      if (chosen != null) {
        return _PlaceEnd.declaredPlace(chosen);
      }
    }

    final MatrixPlace? place = area.placeId == null
        ? null
        : gazetteer.placeById(area.placeId!);
    if (place != null) return _PlaceEnd.forPlace(place, declared: false);

    final Set<String> identity = <String>{
      ...gazetteer.barangayTokens(area.name),
    };
    if (area.isPoblacion) identity.add('poblacion');
    return _PlaceEnd(
      name: area.name,
      identity: Set<String>.unmodifiable(identity),
      scope: Set<String>.unmodifiable(identity),
      barangay: area.name,
      isExact: false,
      isBare: true,
      isBareBarangay: true,
    );
  }

  /// A printed place the GPS resolved ([declared] false) or the rider chose
  /// ([declared] true). Both match rows identically; only provenance differs.
  factory _PlaceEnd.forPlace(MatrixPlace place, {required bool declared}) {
    final Set<String> identity = <String>{place.id};
    final Set<String> scope = <String>{...identity};
    if (place.inPoblacion) scope.add('poblacion');
    return _PlaceEnd(
      name: place.label,
      identity: Set<String>.unmodifiable(identity),
      scope: Set<String>.unmodifiable(scope),
      barangay: place.isCluster ? null : place.barangay,
      isExact: true,
      isBare: false,
      isDeclared: declared,
    );
  }

  /// The rider chose a printed place.
  factory _PlaceEnd.declaredPlace(MatrixPlace place) =>
      _PlaceEnd.forPlace(place, declared: true);

  /// One of the printed origins, used only to read a spoke's hub fare.
  factory _PlaceEnd.hub(String token) => _PlaceEnd(
    name: token == 'terminal' ? 'Land Transport Terminal' : 'Poblacion',
    identity: Set<String>.unmodifiable(<String>{token}),
    scope: Set<String>.unmodifiable(<String>{token}),
    barangay: null,
    isExact: true,
    isBare: false,
  );

  /// The rider chose the whole barangay, matching a row printed as its bare
  /// name (row 5, "Poblacion → Bay-ang").
  factory _PlaceEnd.declaredBarangay(String name, PlaceGazetteer gazetteer) {
    final List<String> tokens = gazetteer.barangayTokens(name);
    return _PlaceEnd(
      name: name,
      identity: Set<String>.unmodifiable(tokens),
      scope: Set<String>.unmodifiable(tokens),
      barangay: name,
      isExact: true,
      isBare: false,
      isDeclared: true,
      isBareBarangay: true,
    );
  }

  _EndMatch matchOrigin(PrintedPlace printed) {
    if (scope.any(printed.tokens.contains)) return _EndMatch.strong;
    // A place physically inside a barangay can use a row printed for that
    // whole barangay as its origin (row 14, "CALAMBA → Crossing"). This is a
    // weak match, so a sitio's own printed row always wins over its barangay's.
    if (barangay != null && printed.barangay == barangay) {
      return _EndMatch.weak;
    }
    return _EndMatch.none;
  }

  _EndMatch matchDestination(PrintedPlace printed) {
    if (identity.any(printed.tokens.contains)) return _EndMatch.strong;
    if (isExact) return _EndMatch.none;
    if (barangay != null && printed.barangay == barangay) {
      return _EndMatch.weak;
    }
    return _EndMatch.none;
  }
}

/// One printed row that covers the ride, with how exactly its destination
/// side matched.
class _RowHit {
  const _RowHit(this.route, this.originStrong, this.destinationStrong);

  final FareRoute route;
  final bool originStrong;
  final bool destinationStrong;
}

/// The hub rows that price one spoke from one printed hub.
class _LegProbe {
  const _LegProbe({required this.amounts, required this.rows});

  /// Distinct printed amounts. More than one means the sitio decides.
  final Set<double> amounts;

  /// Matching rows, strongest destination match and lowest row first.
  final List<_RowHit> rows;

  /// True when the hub prints exactly one fare for the spoke.
  bool get isSingle => amounts.length == 1 && rows.isNotEmpty;

  /// The row that carries [amounts]'s single fare.
  FareRoute? get row => rows.isEmpty ? null : rows.first.route;
}
