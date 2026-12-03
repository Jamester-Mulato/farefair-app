import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/services/fare_instrument_catalog.dart';
import 'package:farefair/services/fare_reference_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, Object?> raw;
  late FareReference reference;

  setUpAll(() async {
    final String payload = await rootBundle.loadString(
      FareReferenceRepository.assetPath,
    );
    raw = (jsonDecode(payload) as Map).cast<String, Object?>();
    reference = FareReference.fromJson(raw);
  });

  test('the bundled reference is the seeded 66-row posting', () {
    expect(reference.cityId, 'cabadbaran');
    expect(reference.province, 'Agusan del Norte');
    expect(reference.routes.length, 66);
    expect(reference.matrix.minimumRegularFare, 9);
    expect(reference.matrix.minimumDiscountedFare, closeTo(7.2, 0.001));
    expect(reference.matrix.discountRate, closeTo(0.2, 0.001));
    expect(reference.matrix.provisional, isFalse);
    // The void board matrix added a per-km mechanism; the posting has none.
    final Map<String, Object?> matrix = (raw['fareMatrix'] as Map)
        .cast<String, Object?>();
    expect(matrix.containsKey('perKmBeyondPoblacion'), isTrue);
    expect(matrix['perKmBeyondPoblacion'], isNull);
  });

  test('every route carries the printed regular and 20% discounted fare', () {
    for (final FareRoute route in reference.routes) {
      expect(route.row, greaterThan(0));
      expect(route.from, isNotEmpty);
      expect(route.to, isNotEmpty);
      expect(route.regular, greaterThanOrEqualTo(9));
      expect(route.regular, lessThanOrEqualTo(70));
      expect(route.discounted, closeTo(route.regular * 0.8, 0.011));
    }
    expect(reference.routes.first.regular, 9);
    expect(reference.routes.first.discounted, closeTo(7.2, 0.001));
  });

  test('route lookups and search use the printed table only', () {
    final FareRoute bayabas = reference.routeFor('Poblacion', 'Bayabas')!;
    expect(bayabas.regular, 35);
    expect(bayabas.discounted, closeTo(28, 0.001));

    // Direction-insensitive: the posting says fares apply both ways.
    final FareRoute reverse = reference.routeFor('Bayabas', 'Poblacion')!;
    expect(reverse.row, bayabas.row);

    expect(reference.routeFor('Poblacion', 'Sanghan (Compact)'), isNull);
    expect(reference.search('luna'), isNotEmpty);
    expect(reference.search('LUNA').length, reference.search('luna').length);
    expect(reference.search('no-such-place'), isEmpty);
  });

  test('the legal chain keeps every status in order', () {
    expect(
      reference.instruments.map((instrument) => instrument.status).toList(),
      <String>['valid', 'posted', 'suspended', 'void', 'not_posted'],
    );
    final FareInstrument valid = reference.instruments.first;
    expect(valid.number, 'Special City Ordinance No. 2020-012');
    expect(valid.baseFare, 9);
    expect(valid.succeedingKmRate, 0);

    final FareInstrument voided = reference.instruments.firstWhere(
      (row) => row.status == 'void',
    );
    expect(voided.number, 'City Ordinance No. 2026-011');
    expect(voided.statusNote, contains('432-2026'));

    final FareInstrument board = reference.instruments.firstWhere(
      (row) => row.status == 'not_posted',
    );
    expect(board.baseFare, 13);
    expect(board.statusNote, contains('Never posted'));
  });

  test(
    'the province inventory covers all 12 LGUs and exposes Butuan bands',
    () {
      expect(reference.lgus.length, 12);
      expect(reference.lgus.map((lgu) => lgu.id).toSet(), <String>{
        'butuan',
        'cabadbaran',
        'buenavista',
        'carmen',
        'jabonga',
        'kitcharao',
        'las_nieves',
        'magallanes',
        'nasipit',
        'rtr',
        'santiago',
        'tubay',
      });
      expect(
        reference.lgus
            .where((lgu) => lgu.hasNumericSchedule)
            .map((lgu) => lgu.id)
            .toList(),
        <String>['butuan', 'cabadbaran'],
      );

      final butuan = reference.lguFor('butuan')!;
      expect(butuan.name, 'Butuan City');
      expect(butuan.instrument.number, 'SP Ordinance No. 6824-2023');
      expect(butuan.baseIncludesKm, 4);
      expect(butuan.succeedingPerKm, isNull);
      expect(butuan.bands.length, 6);
      expect(butuan.bands.first.baseFare, 8);
      expect(butuan.bands.last.baseFare, 13);
      expect(butuan.relatedInstruments.length, 3);

      final cabadbaran = reference.lguFor('cabadbaran')!;
      expect(cabadbaran.routeCount, 66);
      expect(
        cabadbaran.instrument.number,
        'Special City Ordinance No. 2020-012',
      );
      expect(cabadbaran.instrument.reviewResolution, '2020-res-402');
    },
  );

  test('all 249 bundled places are barangays inside the province', () {
    expect(reference.places.length, 249);
    for (final FarePlace place in reference.places) {
      expect(place.name, isNotEmpty);
      expect(reference.lguFor(place.lguId), isNotNull, reason: place.name);
      expect(place.lguName, isNot(contains('Mainit')));
    }
    expect(reference.searchPlaces('Poblacion'), isNotEmpty);
    expect(reference.searchPlaces('Cabadbaran'), isNotEmpty);
    expect(reference.searchPlaces('Davao'), isEmpty);
    expect(reference.searchPlaces('no-such-place'), isEmpty);
  });

  test('the repository memoizes the parsed reference', () async {
    final first = await FareReferenceRepository.instance.load();
    final second = await FareReferenceRepository.instance.load();
    expect(first, isNotNull);
    expect(identical(first, second), isTrue);
    expect(FareReferenceRepository.instance.cached, same(first));
  });

  test('a 66-row 2009 seed replaces the 122-row LGU table', () {
    addTearDown(FareInstrumentCatalog.reset);
    final Map<String, Object?> pack = (jsonDecode(jsonEncode(raw)) as Map)
        .cast<String, Object?>();
    pack['routes'] = <Map<String, Object?>>[
      for (int row = 1; row <= 122; row++)
        <String, Object?>{
          'row': row,
          'from': 'Poblacion',
          'to': 'Old route $row',
          'regular': 9,
          'discounted': 7.2,
        },
    ];

    final Map<String, Object?> seed = <String, Object?>{
      'audience': 'lgu',
      'cityId': 'cabadbaran',
      'vehicleId': 'tricycle',
      'version': 11,
      'sha256': 'abcdef1234567890',
      'instrumentId': 'city-ordinance-no-2009-01',
      'effectiveFrom': 'Fri Jul 17',
      'minimumRegularFare': 6,
      'minimumDiscountedFare': 4.8,
      'discountRate': 0.2,
      'ordinance': <String, Object?>{
        'number': 'City Ordinance No. 2009-01',
        'title':
            'AN ORDINANCE ESTABLISHING AN NEW RATE OF FARE ON ALL '
            'TRICYCLES FOR HIRE PLYING WITHIN THE CITY OF CABADBARAN, '
            'AGUSAN DEL NORTE.',
      },
      'routes': <Map<String, Object?>>[
        for (int row = 1; row <= 66; row++)
          <String, Object?>{
            'row': row,
            'from': row == 2 ? 'Land Transport Terminal' : 'Poblacion',
            'to': row == 2 ? 'Poblacion' : 'New route $row',
            'regular': 6,
            'discounted': 4.8,
          },
      ],
    };

    expect(FareReferenceRepository.applySeedToPack(pack, seed), isTrue);
    final FareReference seeded = FareReference.fromJson(pack);
    expect(seeded.routesFor(driver: false).length, 66);
    expect(
      seeded.routesFor(driver: true).length,
      reference.driverRoutes.length,
    );
    expect(seeded.matrix.notes, contains('TRICYCLES'));
    expect(seeded.matrix.minimumRegularFare, 6);
    expect(seeded.matrix.minimumDiscountedFare, 4.8);

    final FareInstrument card = seeded.instruments.firstWhere(
      (FareInstrument instrument) =>
          instrument.id == 'city-ordinance-no-2009-01',
    );
    expect(card.number, 'City Ordinance No. 2009-01');
    expect(card.title, contains('TRICYCLES'));
    expect(FareInstrumentCatalog.lgu.id, 'city-ordinance-no-2009-01');
    expect(FareInstrumentCatalog.lgu.shortLabel, 'City Ordinance No. 2009-01');
  });
}
