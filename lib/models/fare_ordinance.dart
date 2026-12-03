import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

class FareOrdinance {
  final String id;
  final String title;
  final String municipality;
  final String ordinanceNumber;
  final String dateEnacted;
  final String summary;
  final String vehicleApplicability;
  final double baseFare;
  final double succeedingKmRate;
  final String discountTerms;

  const FareOrdinance({
    required this.id,
    required this.title,
    required this.municipality,
    required this.ordinanceNumber,
    required this.dateEnacted,
    required this.summary,
    required this.vehicleApplicability,
    required this.baseFare,
    required this.succeedingKmRate,
    required this.discountTerms,
  });

  static const List<FareOrdinance> sampleOrdinances = [
    FareOrdinance(
      id: 'cabadbaran-sco-2020-012',
      title: 'Special City Ordinance No. 2020-012',
      municipality: 'Cabadbaran City, Agusan del Norte',
      ordinanceNumber: 'Special City Ordinance No. 2020-012',
      dateEnacted: '2020-07-22',
      summary:
          'Tricycle-for-hire fare schedule for Cabadbaran City: P9.00 within Poblacion and from the Land Transport Terminal, plus a closed per-route table from P9.00 to P70.00. The city\'s 17 July 2026 posting reproduces the table row for row.',
      vehicleApplicability: 'Tricycle',
      baseFare: 9.0,
      succeedingKmRate: 0.0,
      discountTerms:
          'No discount column is printed. The statutory 20% student, senior and PWD discount is applied from RA 9442, RA 9994, RA 10754 and RA 11314: P7.20 on the P9.00 minimum.',
    ),
    FareOrdinance(
      id: 'butuan-sp-6824-2023',
      title: 'Motorized Tricycle-for-hire and Motorela-for-hire Fare Rates Ordinance',
      municipality: 'Butuan City, Agusan del Norte',
      ordinanceNumber: 'SP Ordinance No. 6824-2023',
      dateEnacted: '2023-04',
      summary:
          'Fuel-indexed base fare for tricycle-for-hire: P8.00 to P13.00 for the first 4 km across six pump-price bands. The ordinance publishes no succeeding per-kilometre rate, so the app displays the band table instead of computing a fare.',
      vehicleApplicability: 'Tricycle, Motorela',
      baseFare: 8.0,
      succeedingKmRate: 0.0,
      discountTerms:
          '20% statutory discount for students, seniors and PWDs on the applicable band.',
    ),
  ];

  /// Serializes this ordinance into a JSON-friendly map.
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'municipality': municipality,
        'ordinanceNumber': ordinanceNumber,
        'dateEnacted': dateEnacted,
        'summary': summary,
        'vehicleApplicability': vehicleApplicability,
        'baseFare': baseFare,
        'succeedingKmRate': succeedingKmRate,
        'discountTerms': discountTerms,
      };

  /// Rebuilds an ordinance from a JSON-friendly map.
  static FareOrdinance fromMap(Map<String, Object?> map) => FareOrdinance(
        id: map['id']! as String,
        title: map['title']! as String,
        municipality: map['municipality']! as String,
        ordinanceNumber: map['ordinanceNumber']! as String,
        dateEnacted: map['dateEnacted']! as String,
        summary: map['summary']! as String,
        vehicleApplicability: map['vehicleApplicability']! as String,
        baseFare: (map['baseFare']! as num).toDouble(),
        succeedingKmRate: (map['succeedingKmRate']! as num).toDouble(),
        discountTerms: map['discountTerms']! as String,
      );

  /// Serializes the bundled catalog (asset-style JSON payload).
  static String encodeSamples() =>
      jsonEncode([for (final FareOrdinance o in sampleOrdinances) o.toMap()]);

  /// Isolate entry point: decodes the ordinance JSON catalog off the main UI
  /// isolate (frame-perfect initializer warmup via `compute()`).
  static List<FareOrdinance> _parseCatalog(String encoded) => [
        for (final dynamic m in jsonDecode(encoded) as List<dynamic>)
          FareOrdinance.fromMap((m as Map).cast<String, Object?>()),
      ];

  /// Lazily loads (and memoizes) the ordinance catalog on a background
  /// isolate so first-frame UI never pays the JSON parse cost.
  static Future<List<FareOrdinance>>? _catalogFuture;

  static Future<List<FareOrdinance>> loadCatalogAsync() {
    return _catalogFuture ??= compute(_parseCatalog, encodeSamples());
  }
}

