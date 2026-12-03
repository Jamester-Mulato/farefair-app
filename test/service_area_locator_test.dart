import 'package:farefair/services/boundary_overlay_repository.dart';
import 'package:farefair/services/service_area_locator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Interior points sampled with GDAL from the shipped GeoJSON (60 m inside
/// each polygon so no test point sits on a seam). Each expected name is the
/// polygon that geometrically contains the coordinate.
const List<(double, double, String, String)> _barangayFixtures =
    <(double, double, String, String)>[
      (9.084363, 125.589201, 'Antonio Luna', 'PH1600203002'),
      (9.194048, 125.671459, 'Concepcion', 'PH1600203013'),
      (9.083020, 125.547148, 'La Union', 'PH1600203018'),
      (9.105459, 125.683700, 'Mahaba', 'PH1600203041'),
      (9.123059, 125.532355, 'Poblacion 1', 'PH1600203021'),
      (9.122612, 125.542855, 'Poblacion 9', 'PH1600203032'),
      (9.079679, 125.570022, 'Sanghan', 'PH1600203037'),
    ];

const List<(double, double, String, String)> _lguFixtures =
    <(double, double, String, String)>[
      (9.143807, 125.665412, 'Cabadbaran City', 'PH1600203'),
      (8.905462, 125.553261, 'Butuan City', 'PH1600202'),
      (8.978130, 125.263346, 'Carmen', 'PH1600204'),
      (8.734812, 125.565198, 'Las Nieves', 'PH1600207'),
      (9.031215, 125.541764, 'Magallanes', 'PH1600208'),
      (9.420631, 125.635431, 'Kitcharao', 'PH1600206'),
      (8.873266, 125.411988, 'Buenavista', 'PH1600201'),
      (9.373116, 125.650184, 'Jabonga', 'PH1600205'),
      (8.929186, 125.334375, 'Nasipit', 'PH1600209'),
      (9.057060, 125.649016, 'Remedios T. Romualdez', 'PH1600212'),
      (9.264595, 125.644254, 'Santiago', 'PH1600210'),
      (9.226037, 125.529832, 'Tubay', 'PH1600211'),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ServiceAreaLocator locator = ServiceAreaLocator.instance;

  setUpAll(() async {
    expect(await locator.ensureLoaded(), isTrue);
  });

  test('parses the whole boundary pack', () {
    expect(locator.lguCount, 12);
    expect(locator.barangayCount, 31);
    final BoundaryOverlays? overlays =
        BoundaryOverlayRepository.instance.cached;
    expect(overlays, isNotNull);
    expect(overlays!.attribution, contains('NAMRIA'));
  });

  test('resolves sampled barangays to the containing polygon', () {
    for (final (double lat, double lng, String name, String pcode)
        in _barangayFixtures) {
      final ServiceArea? area = locator.locateBarangay(lat, lng);
      expect(area, isNotNull, reason: '$name ($lat, $lng) should resolve');
      expect(area!.name, name);
      expect(area.pcode, pcode);
      expect(area.level, ServiceAreaLevel.barangay);
      expect(area.lguId, 'cabadbaran');
      expect(area.label, '$name, Cabadbaran City');
    }
  });

  test('resolves sampled cities and municipalities', () {
    for (final (double lat, double lng, String name, String pcode)
        in _lguFixtures) {
      final ServiceArea? area = locator.locateLgu(lat, lng);
      expect(area, isNotNull, reason: '$name ($lat, $lng) should resolve');
      expect(area!.name, name);
      expect(area.pcode, pcode);
      expect(area.level, ServiceAreaLevel.lgu);
      expect(area.label, name);
    }
  });

  test('points outside the province resolve to nothing', () {
    // Manila, Cebu, open sea east of the province, and Davao.
    const List<(double, double)> outside = <(double, double)>[
      (14.5995, 120.9842),
      (10.3157, 123.8854),
      (9.1000, 126.4000),
      (7.1907, 125.4553),
    ];
    for (final (double lat, double lng) in outside) {
      expect(locator.locateBarangay(lat, lng), isNull);
      expect(locator.locateLgu(lat, lng), isNull);
    }
  });

  test('a Butuan point is an LGU hit but not a Cabadbaran barangay', () {
    const double lat = 8.905462;
    const double lng = 125.553261;
    expect(locator.locateLgu(lat, lng)?.name, 'Butuan City');
    expect(locator.locateBarangay(lat, lng), isNull);
  });

  group('vehicle scope', () {
    test('only the tricycle is barangay-scoped', () {
      expect(
        ServiceAreaLocator.levelForVehicle('tricycle'),
        ServiceAreaLevel.barangay,
      );
      for (final String id in ServiceAreaLocator.lguScopedVehicleIds) {
        expect(
          ServiceAreaLocator.levelForVehicle(id),
          ServiceAreaLevel.lgu,
          reason: id,
        );
      }
      expect(ServiceAreaLocator.lguScopedVehicleIds, <String>[
        'jeepney',
        'multicab',
        'modern-puj',
        'uv-express',
        'provincial-bus',
      ]);
    });

    test('the tricycle resolves a barangay at the same coordinate', () {
      const double lat = 9.123059;
      const double lng = 125.532355;
      final ServiceArea? tricycle = locator.locateForVehicle(
        'tricycle',
        lat,
        lng,
      );
      final ServiceArea? bus = locator.locateForVehicle(
        'provincial-bus',
        lat,
        lng,
      );
      expect(tricycle?.name, 'Poblacion 1');
      expect(bus?.name, 'Cabadbaran City');
    });
  });

  group('TripServiceArea', () {
    test('a tricycle inside Cabadbaran can be priced', () {
      const TripServiceArea trip = TripServiceArea(
        level: ServiceAreaLevel.barangay,
        vehicleLabel: 'Tricycle',
        pickup: ServiceArea(
          name: 'Poblacion 1',
          parentName: 'Cabadbaran City',
          pcode: 'PH1600203021',
          lguId: 'cabadbaran',
          level: ServiceAreaLevel.barangay,
        ),
        dropoff: ServiceArea(
          name: 'Mahaba',
          parentName: 'Cabadbaran City',
          pcode: 'PH1600203041',
          lguId: 'cabadbaran',
          level: ServiceAreaLevel.barangay,
        ),
      );
      expect(trip.isComplete, isTrue);
      expect(trip.crossesLgu, isFalse);
      expect(trip.canPrice, isTrue);
      expect(trip.blockReason, isNull);
    });

    test('a tricycle collected outside the city is blocked', () {
      const TripServiceArea trip = TripServiceArea(
        level: ServiceAreaLevel.barangay,
        vehicleLabel: 'Tricycle',
        dropoff: ServiceArea(
          name: 'Poblacion 1',
          parentName: 'Cabadbaran City',
          pcode: 'PH1600203021',
          lguId: 'cabadbaran',
          level: ServiceAreaLevel.barangay,
        ),
      );
      expect(trip.canPrice, isFalse);
      expect(trip.blockReason, contains('Pickup is outside Cabadbaran City'));
    });

    test('a road class may cross LGUs', () {
      const TripServiceArea trip = TripServiceArea(
        level: ServiceAreaLevel.lgu,
        vehicleLabel: 'Jeepney',
        pickup: ServiceArea(
          name: 'Cabadbaran City',
          parentName: 'Agusan del Norte',
          pcode: 'PH1600203',
          lguId: 'cabadbaran',
          level: ServiceAreaLevel.lgu,
        ),
        dropoff: ServiceArea(
          name: 'Butuan City',
          parentName: 'Agusan del Norte',
          pcode: 'PH1600202',
          lguId: 'butuan',
          level: ServiceAreaLevel.lgu,
        ),
      );
      expect(trip.crossesLgu, isTrue);
      expect(trip.canPrice, isTrue);
      expect(trip.blockReason, isNull);
    });

    test('a road class with a point outside the province is blocked', () {
      const TripServiceArea trip = TripServiceArea(
        level: ServiceAreaLevel.lgu,
        vehicleLabel: 'Provincial bus',
        pickup: ServiceArea(
          name: 'Butuan City',
          parentName: 'Agusan del Norte',
          pcode: 'PH1600202',
          lguId: 'butuan',
          level: ServiceAreaLevel.lgu,
        ),
      );
      expect(trip.canPrice, isFalse);
      expect(
        trip.blockReason,
        contains('Drop-off is outside Agusan del Norte'),
      );
    });
  });

  group('declared printed place', () {
    const ServiceArea bayAng = ServiceArea(
      name: 'Bay-ang',
      parentName: 'Cabadbaran City',
      pcode: 'PH1600203005',
      lguId: 'cabadbaran',
      level: ServiceAreaLevel.barangay,
      jurisdictionBarangay: 'Bay-ang',
    );

    test('keeps the detected polygon and shows the printed label', () {
      final ServiceArea chosen = bayAng.withDeclaredPlace(
        'bugho_bay_ang',
        label: 'Bugho, Bay-Ang',
      );
      expect(chosen.isDeclared, isTrue);
      expect(chosen.declaredPlaceId, 'bugho_bay_ang');
      expect(chosen.pcode, 'PH1600203005');
      expect(chosen.name, 'Bay-ang');
      expect(chosen.placeId, isNull);
      expect(chosen.label, 'Bugho, Bay-Ang, Cabadbaran City');
    });

    test('clearing the choice returns the barangay reading', () {
      final ServiceArea chosen = bayAng.withDeclaredPlace(
        'bugho_bay_ang',
        label: 'Bugho, Bay-Ang',
      );
      final ServiceArea cleared = chosen.withDeclaredPlace(null);
      expect(cleared.isDeclared, isFalse);
      expect(cleared.declaredPlaceId, isNull);
      expect(cleared.declaredPlaceLabel, isNull);
      expect(cleared.label, 'Bay-ang, Cabadbaran City');
    });
  });
}
