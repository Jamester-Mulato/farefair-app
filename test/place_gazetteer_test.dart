import 'dart:convert';

import 'package:farefair/data/boundary_names.dart';
import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/services/fare_matrix_selector.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/place_gazetteer.dart';
import 'package:farefair/services/service_area_locator.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final PlaceGazetteer gazetteer = PlaceGazetteer.instance;
  final ServiceAreaLocator locator = ServiceAreaLocator.instance;
  late FareReference reference;

  setUpAll(() async {
    expect(await gazetteer.ensureLoaded(), isTrue);
    expect(await locator.ensureLoaded(), isTrue);
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    expect(loaded, isNotNull);
    reference = loaded!;
  });

  test('every printed matrix label resolves to at least one place', () {
    final Map<String, int> unresolved = <String, int>{};
    for (final FareRoute route in reference.routes) {
      for (final String label in <String>[route.from, route.to]) {
        if (label.trim().isEmpty) continue;
        if (gazetteer.resolvePrinted(label).isEmpty) {
          unresolved[label] = (unresolved[label] ?? 0) + 1;
        }
      }
    }
    expect(unresolved, isEmpty, reason: 'labels with no place: $unresolved');
  });

  test('every place is reachable by its own printed label', () {
    for (final MatrixPlace place in gazetteer.places) {
      final PrintedPlace printed = gazetteer.resolvePrinted(place.label);
      expect(
        printed.tokens,
        contains(place.id),
        reason: '${place.label} must resolve back to ${place.id}',
      );
    }
  });

  test('the gazetteer covers the whole table', () {
    expect(gazetteer.places.length, 55);
    expect(gazetteer.places.where((MatrixPlace p) => p.isExact).length, 4);
    expect(gazetteer.placeById('terminal')?.kind, 'terminal');
    expect(gazetteer.placeById('poblacion')?.barangays.length, 12);
  });

  test('a multi-place printed token expands to every place it can mean', () {
    final PrintedPlace either = gazetteer.resolvePrinted(
      'Poblacion or Terminal',
    );
    expect(either.tokens, containsAll(<String>['poblacion', 'terminal']));
    expect(either.barangay, isNull, reason: 'the label spans two barangays');

    final PrintedPlace poblacion = gazetteer.resolvePrinted(
      'Anywhere in Poblacion',
    );
    expect(poblacion.tokens, <String>['poblacion']);
  });

  test('a bare barangay row endpoint resolves as that barangay', () {
    final PrintedPlace bayang = gazetteer.resolvePrinted('Bay-ang');
    expect(bayang.tokens, <String>['barangay:bay_ang']);
    expect(bayang.barangay, 'Bay-ang');
    expect(bayang.place, isNull);

    // Printed in caps in the table, and the only non-hub origin row.
    final PrintedPlace calamba = gazetteer.resolvePrinted('CALAMBA');
    expect(calamba.tokens, <String>['barangay:calamba']);
    expect(calamba.barangay, 'Calamba');
  });

  test('a sitio label resolves to its own place and barangay', () {
    final PrintedPlace mahaba = gazetteer.resolvePrinted('Mahaba Centro');
    expect(mahaba.place?.id, 'mahaba_centro');
    expect(mahaba.barangay, 'Mahaba');
    expect(mahaba.place?.isExact, isFalse);
  });

  test('the barangay table matches the COD-AB boundary table', () {
    final Map<String, String> expected = <String, String>{
      for (final BoundaryName barangay in cabadbaranBarangays)
        barangay.name: barangay.pcode,
    };
    for (final MatrixPlace place in gazetteer.places) {
      final String? barangay = place.barangay;
      if (barangay == null) continue;
      expect(
        place.barangayPcode,
        expected[barangay],
        reason: '${place.label} carries the wrong pcode for $barangay',
      );
    }
  });

  test('every exact place sits in the barangay its label names', () {
    final List<MatrixPlace> exact = gazetteer.places
        .where((MatrixPlace p) => p.isExact)
        .toList();
    expect(exact, hasLength(4));
    for (final MatrixPlace place in exact) {
      final ServiceArea? area = locator.locateBarangay(place.lat!, place.lng!);
      expect(
        area,
        isNotNull,
        reason: '${place.label} must fall inside the city',
      );
      expect(
        area!.name,
        place.barangay,
        reason:
            '${place.label} is declared in ${place.barangay} but the COD-AB '
            'polygon says ${area.name}',
      );
      expect(area.pcode, place.barangayPcode);
    }
  });

  test('the terminal keeps its label even though it sits in Mabini', () {
    final MatrixPlace terminal = gazetteer.placeById('terminal')!;
    expect(terminal.barangay, 'Mabini');
    expect(
      locator.locateBarangay(terminal.lat!, terminal.lng!)?.name,
      'Mabini',
    );

    final ServiceArea? resolved = locator.locateForVehicle(
      'tricycle',
      terminal.lat!,
      terminal.lng!,
    );
    expect(resolved?.placeId, 'terminal');
    expect(resolved?.name, 'Land Transport Terminal');
    expect(resolved?.jurisdictionBarangay, 'Mabini');
    expect(resolved?.label, 'Land Transport Terminal, Cabadbaran City');
  });

  test('a point outside every place radius stays at barangay level', () {
    // Interior of Poblacion 1, ~750 m from the cemetery and 1.6 km from the
    // terminal.
    const double lat = 9.123059;
    const double lng = 125.532355;
    expect(gazetteer.nearestExact(lat, lng), isNull);
    final ServiceArea? area = locator.locateForVehicle('tricycle', lat, lng);
    expect(area?.name, 'Poblacion 1');
    expect(area?.placeId, isNull);
    expect(area?.jurisdictionBarangay, isNull);
  });

  test('the nearest exact place wins when radii overlap', () {
    final MatrixPlace hospital = gazetteer.placeById(
      'cabadbaran_district_hospital_tolosa',
    )!;
    // 20 m north of the hospital gate, still well inside its radius.
    final MatrixPlace? hit = gazetteer.nearestExact(
      hospital.lat! + 0.00018,
      hospital.lng!,
    );
    expect(hit?.id, hospital.id);
  });

  test('the full chain prices a terminal pickup off the terminal row', () {
    // GPS fix at the terminal, drop-off inside Mahaba (sampled polygon
    // interior). The pickup is the terminal even though its polygon is Mabini,
    // so the terminal-only row 54 must be the one quoted.
    final ServiceArea? pickup = locator.locateForVehicle(
      'tricycle',
      9.1173008,
      125.5477519,
    );
    final ServiceArea? dropoff = locator.locateForVehicle(
      'tricycle',
      9.105459,
      125.683700,
    );
    expect(pickup?.placeId, 'terminal');
    expect(dropoff?.name, 'Mahaba');
    expect(dropoff?.placeId, isNull);

    final FareMatrixChoice choice = FareMatrixSelector.choose(
      scope: TripServiceArea(
        level: ServiceAreaLevel.barangay,
        vehicleLabel: 'Tricycle',
        pickup: pickup,
        dropoff: dropoff,
      ),
      vehicleId: 'tricycle',
      reference: reference,
    );
    expect(choice.hasPrintedFare, isTrue);
    expect(choice.regular, 70.0);
    expect(choice.note, contains('Row 54'));
    expect(choice.note, contains('Mahaba Centro'));
  });

  test('the same chain refuses to quote from Poblacion', () {
    final ServiceArea? pickup = locator.locateForVehicle(
      'tricycle',
      9.123059,
      125.532355,
    );
    final ServiceArea? dropoff = locator.locateForVehicle(
      'tricycle',
      9.105459,
      125.683700,
    );
    expect(pickup?.name, 'Poblacion 1');

    final FareMatrixChoice choice = FareMatrixSelector.choose(
      scope: TripServiceArea(
        level: ServiceAreaLevel.barangay,
        vehicleLabel: 'Tricycle',
        pickup: pickup,
        dropoff: dropoff,
      ),
      vehicleId: 'tricycle',
      reference: reference,
    );
    expect(choice.hasPrintedFare, isFalse);
    expect(choice.note, contains('prints no row for Poblacion 1 → Mahaba'));
  });

  test('the bundled JSON declares its coordinate provenance', () async {
    final String payload = await rootBundle.loadString(
      PlaceGazetteer.assetPath,
    );
    final Map<String, dynamic> json =
        jsonDecode(payload) as Map<String, dynamic>;
    expect(json['version'], 1);
    expect(json['cityId'], 'cabadbaran');
    expect(json['note'], contains('label identity'));
    expect(json['barangays'], hasLength(31));
  });
}
