import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/services/fare_instrument_catalog.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the catalog agrees with the bundled fare pack', () async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull);
    final FareReference reference = loaded!;

    final FareMatrixSummary lgu = reference.matrixFor(driver: false);
    expect(lgu.effectiveFrom, FareInstrumentCatalog.lgu.effectiveFrom);
    expect(lgu.minimumRegularFare, FareInstrumentCatalog.lgu.minimumRegular);
    expect(
      lgu.minimumDiscountedFare,
      FareInstrumentCatalog.lgu.minimumDiscounted,
    );
    expect(lgu.perKmBeyondPoblacion, isNull);

    final FareMatrixSummary commuter = reference.matrixFor(driver: true);
    expect(
      commuter.effectiveFrom,
      FareInstrumentCatalog.commuter.effectiveFrom,
    );
    expect(
      commuter.minimumRegularFare,
      FareInstrumentCatalog.commuter.minimumRegular,
    );
    expect(
      commuter.minimumDiscountedFare,
      FareInstrumentCatalog.commuter.minimumDiscounted,
    );
    expect(commuter.perKmBeyondPoblacion, 2.0);
  });

  test('both instrument ids exist in the pack', () async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    final List<String> ids = <String>[
      for (final FareInstrument instrument in loaded!.instruments)
        instrument.id,
    ];

    expect(ids, contains(FareInstrumentCatalog.lgu.id));
    expect(ids, contains(FareInstrumentCatalog.commuter.id));
  });

  test('a published 2009 seed replaces the LGU identity and title', () {
    addTearDown(FareInstrumentCatalog.reset);
    FareInstrumentCatalog.applySeed(<String, Object?>{
      'audience': 'lgu',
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
      'vehicle': <String, Object?>{
        'regulationMatrix':
            'City Ordinance No. 2009-01 — AN ORDINANCE '
            'ESTABLISHING AN NEW RATE OF FARE ON ALL TRICYCLES FOR HIRE '
            'PLYING WITHIN THE CITY OF CABADBARAN, AGUSAN DEL NORTE.',
      },
    });

    expect(FareInstrumentCatalog.lgu.id, 'city-ordinance-no-2009-01');
    expect(FareInstrumentCatalog.lgu.title, contains('TRICYCLES'));
    expect(FareInstrumentCatalog.lgu.title, contains('CABADBARAN'));
    expect(FareInstrumentCatalog.lgu.shortLabel, 'City Ordinance No. 2009-01');
    expect(FareInstrumentCatalog.lgu.minimumRegular, 6);
    expect(FareInstrumentCatalog.lgu.minimumDiscounted, 4.8);
  });
}
