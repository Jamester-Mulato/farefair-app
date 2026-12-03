import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/services/fare_matrix_selector.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/place_gazetteer.dart';
import 'package:farefair/services/service_area_locator.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceArea _barangay(String name, {String? pcode, bool poblacion = false}) =>
    ServiceArea(
      name: name,
      parentName: 'Cabadbaran City',
      pcode: pcode ?? 'PH-$name',
      lguId: 'cabadbaran',
      level: ServiceAreaLevel.barangay,
      isPoblacion: poblacion,
    );

/// A point that resolved to a printed matrix place, exactly as
/// [ServiceAreaLocator.locateTricycle] builds it.
ServiceArea _place(String id) {
  final MatrixPlace place = PlaceGazetteer.instance.placeById(id)!;
  return ServiceArea(
    name: place.label,
    parentName: 'Cabadbaran City',
    pcode: place.barangayPcode ?? 'PH1600203',
    lguId: 'cabadbaran',
    level: ServiceAreaLevel.barangay,
    isPoblacion: place.inPoblacion,
    placeId: place.id,
    jurisdictionBarangay: place.barangay,
  );
}

ServiceArea _lgu(String name, String id, String pcode) => ServiceArea(
  name: name,
  parentName: 'Agusan del Norte',
  pcode: pcode,
  lguId: id,
  level: ServiceAreaLevel.lgu,
);

TripServiceArea _trip(
  ServiceArea? pickup,
  ServiceArea? dropoff, {
  ServiceAreaLevel level = ServiceAreaLevel.barangay,
  String vehicleLabel = 'Tricycle',
}) => TripServiceArea(
  level: level,
  vehicleLabel: vehicleLabel,
  pickup: pickup,
  dropoff: dropoff,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FareReference reference;

  setUpAll(() async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull, reason: 'fare pack must load for selector tests');
    reference = loaded!;
    expect(
      await PlaceGazetteer.instance.ensureLoaded(),
      isTrue,
      reason: 'place gazetteer must load for selector tests',
    );
  });

  group('vehicle scoping', () {
    test('only the tricycle maps to the city ordinance', () {
      expect(
        FareMatrixSelector.choose(
          scope: _trip(
            _barangay('Poblacion 1', poblacion: true),
            _barangay('Poblacion 2', poblacion: true),
          ),
          vehicleId: 'tricycle',
          reference: reference,
        ).kind,
        FareMatrixKind.cityOrdinance,
      );
    });

  });

  group('a tricycle inside Cabadbaran prices off the ordinance table', () {
    test('Poblacion to Poblacion takes the printed ₱9 row', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 1', poblacion: true),
          _barangay('Poblacion 9', poblacion: true),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.kind, FareMatrixKind.cityOrdinance);
      expect(choice.label, FareMatrixSelector.ordinanceLabel);
      expect(choice.regular, 9.0);
      expect(choice.discounted, 7.2);
      expect(choice.note, contains('Anywhere in Poblacion'));
    });

    test('the terminal takes its own printed rows, not Poblacion ones', () {
      // Row 54 is printed as "Land Transport Terminal → Mahaba Centro" only.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _barangay('Mahaba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isTrue);
      expect(choice.regular, 70.0);
      expect(choice.note, contains('Row 54'));
      expect(choice.note, contains('Mahaba Centro'));
    });

    test('a Poblacion pickup cannot borrow a terminal-only row', () {
      // Mahaba has no Poblacion-origin row at all, so ₱70 must not be quoted.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 3', poblacion: true),
          _barangay('Mahaba'),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.kind, FareMatrixKind.cityOrdinance);
      expect(choice.note, contains('prints no row for Poblacion 3 → Mahaba'));
    });

    test('a sitio with two printed origins uses the detected one', () {
      final FareMatrixChoice fromPoblacion = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 3', poblacion: true),
          _place('mabini_plains'),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromPoblacion.regular, 10.0);
      expect(fromPoblacion.note, contains('Row 45'));

      final FareMatrixChoice fromTerminal = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _place('mabini_plains')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromTerminal.regular, 10.0);
      expect(fromTerminal.note, contains('Row 46'));
    });

    test('a barangay with several printed sitio fares is not guessed', () {
      // La Union prints ₱20 for most sitios and ₱30 for three of them.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 1', poblacion: true),
          _barangay('La Union'),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.note, contains('→ La Union'));
      expect(choice.kind, FareMatrixKind.cityOrdinance);
    });

    test('the terminal sees the same La Union range as Poblacion', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _barangay('La Union')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.note, contains('→ La Union'));
      expect(choice.note, contains('(₱20–₱30)'));
    });

    test('a sitio uses its own row, not its barangay row', () {
      // Bay-ang prints ₱20 for the barangay, but Bugho is printed at ₱40.
      // Knowing the sitio must override knowing the barangay.
      final FareMatrixChoice toBugho = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 1', poblacion: true),
          _place('bugho_bay_ang'),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(toBugho.regular, 40.0);
      expect(toBugho.note, contains('Row 6'));

      final FareMatrixChoice fromBugho = FareMatrixSelector.choose(
        scope: _trip(
          _place('bugho_bay_ang'),
          _barangay('Poblacion 1', poblacion: true),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromBugho.regular, 40.0);
      expect(fromBugho.note, contains('Row 6'));
    });

    test('a barangay with no sitio match keeps its printed range', () {
      // Without a sitio coordinate the app knows only "Bay-ang", so it shows
      // every printed fare from that barangay and says the sitio decides.
      final FareMatrixChoice fromPoblacion = FareMatrixSelector.choose(
        scope: _trip(
          _barangay('Poblacion 1', poblacion: true),
          _barangay('Bay-ang'),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromPoblacion.hasPrintedFare, isFalse);
      expect(fromPoblacion.note, contains('(₱20–₱40)'));

      final FareMatrixChoice fromTerminal = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _barangay('Bay-ang')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromTerminal.hasPrintedFare, isFalse);
      expect(fromTerminal.note, contains('(₱35–₱40)'));
    });

    test('a located sitio prices its own row in both directions', () {
      final FareMatrixChoice outbound = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _place('pandanon_mabini')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(outbound.regular, 15.0);
      expect(outbound.note, contains('Row 51'));

      final FareMatrixChoice inbound = FareMatrixSelector.choose(
        scope: _trip(
          _place('pandanon_mabini'),
          _barangay('Poblacion 1', poblacion: true),
        ),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(inbound.regular, 15.0);
      expect(inbound.note, contains('Row 51'));
    });

    test('a terminal start resolves the barangay-origin row', () {
      // Row 14 is the table's only non-hub origin.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_barangay('Calamba'), _place('crossing_national_highway')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.regular, 40.0);
      expect(choice.note, contains('Row 14'));
    });

    test('two non-Poblacion barangays are not silently composed', () {
      // Mahaba prints one hub fare (₱70) but La Union prints two (₱20/₱30),
      // so the second ride cannot be chosen without the sitio.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_barangay('Mahaba'), _barangay('La Union')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.isDerived, isFalse);
      expect(choice.note, contains('no two-ride total'));
      expect(choice.note, contains('the sitio decides'));
      expect(choice.note, contains('Mahaba → La Union'));
    });

    test('a trip within one rural barangay is not invented', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_barangay('Calamba'), _barangay('Calamba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.note, contains('within one barangay'));
    });

    test('standing at one place quotes the printed minimum', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('terminal'), _place('terminal')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.regular, 9.0);
      expect(choice.note, contains('Land Transport Terminal'));
    });
  });

  group('a spoke-to-spoke pair quotes the two published rides', () {
    test('Bugho to Malico sums rows 6 and 13', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('bugho_bay_ang'), _place('malico_calamba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.kind, FareMatrixKind.cityOrdinance);
      expect(choice.fallback, FareFallback.twoRide);
      expect(choice.isDerived, isTrue);
      expect(choice.label, '2 rides');
      expect(choice.regular, 90.0);
      expect(choice.discounted, 72.0);
      expect(choice.basisRows, <int>[6, 13]);
      expect(choice.note, contains('Row 6 (₱40)'));
      expect(choice.note, contains('Row 13 (₱50)'));
      expect(choice.note, contains('₱90'));
      expect(choice.note, contains('contract (pakyaw) trip'));
    });

    test('the same pair quotes the same amount in reverse', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('malico_calamba'), _place('bugho_bay_ang')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.fallback, FareFallback.twoRide);
      expect(choice.regular, 90.0);
      expect(choice.basisRows.toSet(), <int>{6, 13});
    });

    test('two terminal-priced spokes sum their own rows', () {
      // Row 54 and row 56 are printed from the terminal only.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('mahaba_centro'), _place('puting_bato_centro')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.fallback, FareFallback.twoRide);
      expect(choice.regular, 120.0);
      expect(choice.basisRows, <int>[54, 56]);
    });

    test('bare barangays with one printed fare still compose', () {
      // Sanghan prints ₱20 and Mahaba ₱70, each as a single hub row.
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_barangay('Sanghan'), _barangay('Mahaba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.fallback, FareFallback.twoRide);
      expect(choice.regular, 90.0);
      expect(choice.basisRows, <int>[57, 54]);
    });

    test('an ambiguous spoke keeps the sitio note instead of a total', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('mahaba_centro'), _barangay('La Union')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.note, contains('the sitio decides'));
      expect(choice.note, contains('(₱20–₱30)'));
    });

    test('spokes priced from different hubs add the printed hub link', () {
      // Bay-ang's own row starts at Poblacion (row 5); Mahaba's starts at the
      // terminal (row 54). The published route is therefore three rides,
      // including the printed Poblacion ↔ Terminal row 2.
      final ServiceArea bayAng = _barangay('Bay-ang')
          .withDeclaredPlace('barangay:bay_ang', label: 'Bay-ang');
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(bayAng, _place('mahaba_centro')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.fallback, FareFallback.multiRide);
      expect(choice.label, '3 rides');
      expect(choice.regular, 99.0);
      expect(choice.basisRows, <int>[5, 2, 54]);
      expect(choice.note, contains('Row 2 (₱9)'));
    });

    test('the other hub-crossing direction is the same three rides', () {
      final ServiceArea bayAng = _barangay('Bay-ang')
          .withDeclaredPlace('barangay:bay_ang', label: 'Bay-ang');
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('mahaba_centro'), bayAng),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.fallback, FareFallback.multiRide);
      expect(choice.regular, 99.0);
      expect(choice.basisRows, <int>[54, 2, 5]);
    });

    test('a two-ride amount is never a per-kilometre interpolation', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_place('bugho_bay_ang'), _place('malico_calamba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      double printedSum = 0;
      for (final int row in choice.basisRows) {
        printedSum += reference.routes
            .firstWhere((FareRoute route) => route.row == row)
            .regular;
      }
      expect(choice.regular, printedSum);
      expect(choice.note, isNot(contains('km')));
    });

    test('every barangay pair returns a rule-based answer', () {
      const List<String> barangays = <String>[
        'Antonio Luna',
        'Bay-ang',
        'Bayabas',
        'Caasinan',
        'Cabinet',
        'Calamba',
        'Calibunan',
        'Comagascas',
        'Concepcion',
        'Del Pilar',
        'Katugasan',
        'Kauswagan',
        'La Union',
        'Mabini',
        'Mahaba',
        'Poblacion 1',
        'Poblacion 10',
        'Poblacion 11',
        'Poblacion 12',
        'Poblacion 2',
        'Poblacion 3',
        'Poblacion 4',
        'Poblacion 5',
        'Poblacion 6',
        'Poblacion 7',
        'Poblacion 8',
        'Poblacion 9',
        'Puting Bato',
        'Sanghan',
        'Soriano',
        'Tolosa',
      ];

      for (final String from in barangays) {
        for (final String to in barangays) {
          final FareMatrixChoice choice = FareMatrixSelector.choose(
            scope: _trip(
              _barangay(from, poblacion: from.startsWith('Poblacion ')),
              _barangay(to, poblacion: to.startsWith('Poblacion ')),
            ),
            vehicleId: 'tricycle',
            reference: reference,
          );
          expect(
            choice.kind,
            FareMatrixKind.cityOrdinance,
            reason: '$from → $to',
          );
          expect(choice.note, isNotEmpty, reason: '$from → $to');
          if (choice.isDerived) {
            expect(
              choice.basisRows.length,
              inInclusiveRange(2, 3),
              reason: '$from → $to',
            );
            expect(choice.regular, greaterThan(0), reason: '$from → $to');
          }
        }
      }
    });
  });

  group('the printed-place picker resolves a barangay-wide end', () {
    test('Poblacion to Bay-ang offers all four printed places', () {
      final List<FarePlaceOption> options = FareMatrixSelector.optionsFor(
        scope: _trip(
          _barangay('Poblacion 1', poblacion: true),
          _barangay('Bay-ang'),
        ),
        end: FareEnd.dropoff,
        reference: reference,
      );
      expect(options.map((FarePlaceOption o) => o.placeId).toList(), <String>[
        'barangay:bay_ang',
        'bung_aw_bay_ang',
        'dal_as_bay_ang',
        'bugho_bay_ang',
      ]);
      expect(options.map((FarePlaceOption o) => o.regular).toList(), <double>[
        20,
        35,
        35,
        40,
      ]);
      expect(options.first.label, 'Bay-ang');
      expect(options.first.isBareBarangay, isTrue);
      expect(options.last.row, 6);
    });

    test('the terminal only sees the sitio rows that start there', () {
      final List<FarePlaceOption> options = FareMatrixSelector.optionsFor(
        scope: _trip(_place('terminal'), _barangay('Bay-ang')),
        end: FareEnd.dropoff,
        reference: reference,
      );
      expect(options.map((FarePlaceOption o) => o.regular).toList(), <double>[
        35,
        35,
        40,
      ]);
      expect(
        options.any((FarePlaceOption o) => o.isBareBarangay),
        isFalse,
        reason: 'row 5 is printed from Poblacion only',
      );
    });

    test('choosing Bugho quotes its own ₱40 row in both directions', () {
      final ServiceArea bugho = _barangay('Bay-ang')
          .withDeclaredPlace('bugho_bay_ang', label: 'Bugho, Bay-Ang');

      final FareMatrixChoice toBugho = FareMatrixSelector.choose(
        scope: _trip(_barangay('Poblacion 1', poblacion: true), bugho),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(toBugho.regular, 40.0);
      expect(toBugho.note, contains('Row 6'));

      final FareMatrixChoice fromBugho = FareMatrixSelector.choose(
        scope: _trip(bugho, _barangay('Poblacion 1', poblacion: true)),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(fromBugho.regular, 40.0);
      expect(fromBugho.note, contains('Row 6'));
    });

    test('choosing the bare barangay keeps row 5 and drops the sitios', () {
      final ServiceArea bayAng = _barangay('Bay-ang')
          .withDeclaredPlace('barangay:bay_ang', label: 'Bay-ang');

      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(_barangay('Poblacion 1', poblacion: true), bayAng),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.regular, 20.0);
      expect(choice.note, contains('Row 5'));
    });

    test('the pickup end offers the same printed places', () {
      final List<FarePlaceOption> options = FareMatrixSelector.optionsFor(
        scope: _trip(
          _barangay('Bay-ang'),
          _barangay('Poblacion 1', poblacion: true),
        ),
        end: FareEnd.pickup,
        reference: reference,
      );
      expect(options.length, 4);
      expect(options.map((FarePlaceOption o) => o.regular), contains(20.0));
    });

    test('a GPS-resolved place needs no picker', () {
      expect(
        FareMatrixSelector.optionsFor(
          scope: _trip(_place('terminal'), _barangay('Bay-ang')),
          end: FareEnd.pickup,
          reference: reference,
        ),
        isEmpty,
      );
    });
  });

  group('an unresolvable end blocks the quote', () {
    test('a tricycle with no pickup is blocked', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(null, _barangay('Mahaba')),
        vehicleId: 'tricycle',
        reference: reference,
      );
      expect(choice.kind, FareMatrixKind.blocked);
      expect(choice.hasPrintedFare, isFalse);
      expect(choice.note, contains('No published matrix'));
    });

    test('a provincial bus dropped outside the province is blocked', () {
      final FareMatrixChoice choice = FareMatrixSelector.choose(
        scope: _trip(
          _lgu('Butuan City', 'butuan', 'PH1600202'),
          null,
          level: ServiceAreaLevel.lgu,
          vehicleLabel: 'Provincial bus',
        ),
        vehicleId: 'provincial-bus',
        reference: reference,
      );
      expect(choice.kind, FareMatrixKind.blocked);
      expect(choice.label, 'Outside licensed area');
    });
  });
}
