import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/fare_reference.dart';
import 'fare_instrument_catalog.dart';
import 'fare_seed_store.dart';

/// Loads the generated mobile fare reference for the active LGU.
///
/// The payload is a bundled asset, so this works with the radio off. Parsing
/// happens once and is memoized; a load failure is swallowed so the fare
/// screen can fall back to the city profile's ordinance list.
class FareReferenceRepository {
  FareReferenceRepository._();

  static final FareReferenceRepository instance = FareReferenceRepository._();

  /// Bumped when a published seed changes the reference, so the fare state can
  /// rebuild its vehicle fares without waiting for a screen to be reopened.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static const String assetPath = 'assets/data/agusan_del_norte_fares.json';

  FareReference? _cached;
  Future<FareReference?>? _pending;

  /// The parsed reference, or null before [load] completes / after a failure.
  FareReference? get cached => _cached;

  Future<FareReference?> load() {
    final FareReference? cached = _cached;
    if (cached != null) return Future<FareReference?>.value(cached);
    return _pending ??= _load();
  }

  /// Re-reads the cached seed after a sync. A published ordinance must replace
  /// the old route table while the LGU screen is open, not only after a restart.
  Future<FareReference?> reload() {
    _cached = null;
    _pending = null;
    return load();
  }

  Future<FareReference?> _load() async {
    try {
      final String raw = await rootBundle.loadString(assetPath);
      final Map<String, Object?> json = (jsonDecode(raw) as Map)
          .cast<String, Object?>();

      FareInstrumentCatalog.reset();
      _seedVersion = 0;

      // Only an LGU seed is applied. The commuter interface is the bundled
      // 68-row matrix and must never inherit an ordinance's rows or base fare,
      // including a stale commuter seed cached by an earlier build.
      Map<String, Object?>? seed = await FareSeedStore.read();
      if (seed != null && seed['audience'] != 'lgu') {
        await FareSeedStore.clear();
        seed = null;
      }
      if (applySeedToPack(json, seed)) {
        _seedVersion = (seed!['version'] as num?)?.toInt() ?? 0;
        revision.value += 1;
      }

      final FareReference reference = FareReference.fromJson(json);
      _cached = reference;
      return reference;
    } catch (_) {
      _pending = null;
      return null;
    }
  }

  /// Applies one published LGU seed to the bundled pack.
  ///
  /// Exposed for the regression test that proves a 66-row 2009 ordinance
  /// replaces a 122-row 2020 table instead of merging with it.
  @visibleForTesting
  static bool applySeedToPack(
    Map<String, Object?> json,
    Map<String, Object?>? seed,
  ) {
    if (seed == null) return false;
    if (seed['audience'] != 'lgu') return false;
    if (seed['cityId'] != 'cabadbaran' || seed['vehicleId'] != 'tricycle') {
      return false;
    }
    final Object? rawRoutes = seed['routes'];
    if (rawRoutes is! List || rawRoutes.isEmpty) return false;
    final List<dynamic> routes = rawRoutes;

    final String hash = (seed['sha256'] ?? '').toString();
    final String shortHash = hash.length >= 8 ? hash.substring(0, 8) : hash;
    final String source = 'Fare seed v${seed['version']} · $shortHash';
    final Map<String, Object?> matrix =
        (json['fareMatrix'] as Map?)?.cast<String, Object?>() ??
        <String, Object?>{};
    if (seed['effectiveFrom'] != null) {
      matrix['effectiveFrom'] = seed['effectiveFrom'];
    }
    matrix['source'] = source;
    matrix['notes'] = (seed['ordinance'] as Map?)?['title'] ?? matrix['notes'];
    matrix['minimumRegularFare'] =
        seed['minimumRegularFare'] ?? matrix['minimumRegularFare'];
    matrix['minimumDiscountedFare'] =
        seed['minimumDiscountedFare'] ?? matrix['minimumDiscountedFare'];
    matrix['discountRate'] = seed['discountRate'] ?? matrix['discountRate'];
    json['fareMatrix'] = matrix;
    // Replace, never append or merge. The newly published ordinance is the
    // whole LGU table; any row it does not print must disappear.
    json['routes'] = routes;
    _applySeedInstrument(json, seed, 'lgu');
    FareInstrumentCatalog.applySeed(seed);
    return true;
  }

  /// Replaces the matching entry in the instrument list so the Laws window
  /// shows the seeded ordinance, not the stale bundled card.
  static void _applySeedInstrument(
    Map<String, Object?> json,
    Map<String, Object?> seed,
    String audience,
  ) {
    final Map<String, Object?> ordinance =
        (seed['ordinance'] as Map?)?.cast<String, Object?>() ??
        const <String, Object?>{};
    final String? rawStatus = ordinance['status'] as String?;
    String status = audience == 'lgu' ? 'valid' : 'not_posted';
    if (rawStatus == 'repealed') {
      status = 'void';
    } else if (rawStatus == 'pending') {
      status = 'pending';
    } else if (rawStatus == 'enacted' || rawStatus == 'amended') {
      status = 'valid';
    }

    final Map<String, Object?> instrument = <String, Object?>{
      'id':
          seed['instrumentId'] ??
          (audience == 'lgu'
              ? 'cabadbaran-sco-2020-012'
              : 'cabadbaran-board-matrix-2026-09-24'),
      'type': audience == 'lgu' ? 'special_city_ordinance' : 'board_matrix',
      'number': ordinance['number'] ?? '',
      'title': ordinance['title'] ?? '',
      'status': status,
      'statusDate': seed['effectiveFrom'] ?? '',
      'statusNote': 'Fare seed v${seed['version']}',
      'summary': ordinance['title'] ?? '',
      'vehicleApplicability': 'Tricycle',
      'date': seed['effectiveFrom'] ?? '',
      'baseFare': seed['minimumRegularFare'],
      'succeedingKmRate': seed['perKmBeyondPoblacion'] ?? 0,
      'discountTerms': ordinance['discountTerms'] ?? '',
    };

    final List<dynamic> instruments = <dynamic>[
      ...(json['instruments'] as List<dynamic>? ?? const <dynamic>[]),
    ];
    final int index = instruments.indexWhere(
      (dynamic entry) => entry is Map && entry['id'] == instrument['id'],
    );
    if (index >= 0) {
      instruments[index] = instrument;
    } else {
      instruments.add(instrument);
    }
    json['instruments'] = instruments;
  }

  int _seedVersion = 0;

  /// Version of the fare seed currently applied, or 0 for the bundled asset.
  int get seedVersion => _seedVersion;
}
