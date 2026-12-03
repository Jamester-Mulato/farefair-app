import 'dart:convert';

import 'package:farefair/data/boundary_names.dart';
import 'package:farefair/services/boundary_overlay_repository.dart';
import 'package:farefair/services/service_area_locator.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// The names a detected boundary reports must come from the hardcoded table in
/// `lib/data/boundary_names.dart`, joined on the PSA/NAMRIA pcode. The Mapbox
/// basemap labels are display-only: if they are missing, localized or out of
/// date, detection and fare selection are unaffected.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<Map<String, Object?>>> features(String asset) async {
    final Map<String, Object?> json = (jsonDecode(
      await rootBundle.loadString(asset),
    ) as Map).cast<String, Object?>();
    return <Map<String, Object?>>[
      for (final dynamic feature in json['features'] as List<dynamic>)
        ((feature as Map)['properties'] as Map).cast<String, Object?>(),
    ];
  }

  test('the table names all 31 barangays and 12 LGUs', () {
    expect(cabadbaranBarangays, hasLength(31));
    expect(agusanDelNorteLgus, hasLength(12));
    expect(
      agusanDelNorteLgus.where((BoundaryName lgu) => lgu.isCity).length,
      2,
    );
    expect(
      cabadbaranBarangays.where((BoundaryName b) => b.isPoblacion).length,
      12,
    );
  });

  test('pcodes are unique and names are not blank', () {
    for (final List<BoundaryName> table in <List<BoundaryName>>[
      cabadbaranBarangays,
      agusanDelNorteLgus,
    ]) {
      final Set<String> pcodes = <String>{};
      final Set<String> names = <String>{};
      for (final BoundaryName entry in table) {
        expect(entry.pcode, isNotEmpty);
        expect(entry.name.trim(), isNotEmpty);
        expect(pcodes.add(entry.pcode), isTrue, reason: entry.pcode);
        expect(names.add(entry.name), isTrue, reason: entry.name);
      }
    }
  });

  test(
    'every barangay polygon is named by the table, and vice versa',
    () async {
      for (final Map<String, Object?> props in await features(
        'assets/data/geo/cabadbaran_barangays.geojson',
      )) {
        final String pcode = props['pcode']! as String;
        final BoundaryName? named = barangayNameFor(pcode);
        expect(named, isNotNull, reason: 'no hardcoded name for $pcode');
        expect(named!.name, props['name'], reason: pcode);
        expect(named.lguId, props['lgu_id'], reason: pcode);
        expect(named.parentName, props['lgu_name'], reason: pcode);
        expect(named.isPoblacion, props['is_poblacion'], reason: pcode);
        expect(named.level, ServiceAreaLevel.barangay);
        expect(named.label, '${props['name']}, ${props['lgu_name']}');
      }
      final Set<String> assetPcodes = <String>{
        for (final Map<String, Object?> props in await features(
          'assets/data/geo/cabadbaran_barangays.geojson',
        ))
          props['pcode']! as String,
      };
      expect(assetPcodes, <String>{
        for (final BoundaryName b in cabadbaranBarangays) b.pcode,
      });
    },
  );

  test('every LGU polygon is named by the table, and vice versa', () async {
    for (final Map<String, Object?> props in await features(
      'assets/data/geo/agusan_del_norte_lgus.geojson',
    )) {
      final String pcode = props['pcode']! as String;
      final BoundaryName? named = lguNameFor(pcode);
      expect(named, isNotNull, reason: 'no hardcoded name for $pcode');
      expect(named!.name, props['name'], reason: pcode);
      expect(named.lguId, props['lgu_id'], reason: pcode);
      expect(named.level, ServiceAreaLevel.lgu);
      expect(named.isCity, props['lgu_class'] == 'city', reason: pcode);
    }
    final Set<String> assetPcodes = <String>{
      for (final Map<String, Object?> props in await features(
        'assets/data/geo/agusan_del_norte_lgus.geojson',
      ))
        props['pcode']! as String,
    };
    expect(assetPcodes, <String>{
      for (final BoundaryName l in agusanDelNorteLgus) l.pcode,
    });
  });

  test('lookups by fare-pack LGU id reach every LGU', () {
    const List<String> fareIds = <String>[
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
    ];
    for (final String id in fareIds) {
      final BoundaryName? named = lguNameForId(id);
      expect(named, isNotNull, reason: id);
      expect(named!.lguId, id);
    }
  });

  test('detection reports the hardcoded name, not a basemap label', () async {
    final ServiceAreaLocator locator = ServiceAreaLocator.instance;
    expect(await locator.ensureLoaded(), isTrue);
    expect(locator.barangayCount, 31);
    expect(locator.lguCount, 12);

    // Interior fixtures sampled with GDAL from the shipped GeoJSON.
    const (double, double) poblacion1 = (9.123059, 125.532355);
    const (double, double) mahaba = (9.105459, 125.683700);
    const (double, double) butuan = (8.905462, 125.553261);

    final ServiceArea? brgy = locator.locateBarangay(
      poblacion1.$1,
      poblacion1.$2,
    );
    expect(brgy?.name, 'Poblacion 1');
    expect(brgy?.isPoblacion, isTrue);
    expect(brgy?.label, 'Poblacion 1, Cabadbaran City');
    expect(brgy?.pcode, barangayNameFor(brgy!.pcode)!.pcode);

    final ServiceArea? outer = locator.locateBarangay(mahaba.$1, mahaba.$2);
    expect(outer?.name, 'Mahaba');
    expect(outer?.isPoblacion, isFalse);

    final ServiceArea? city = locator.locateLgu(butuan.$1, butuan.$2);
    expect(city?.name, 'Butuan City');
    expect(city?.lguId, 'butuan');
    expect(city?.label, 'Butuan City');
  });

  test('the overlay attribution still names PSA and NAMRIA', () async {
    final BoundaryOverlays? overlays = await BoundaryOverlayRepository.instance
        .load();
    expect(overlays, isNotNull);
    expect(overlays!.attribution, contains('PSA'));
    expect(overlays.attribution, contains('NAMRIA'));
    expect(overlays.barangayCount, 31);
    expect(overlays.lguCount, 12);
  });
}
