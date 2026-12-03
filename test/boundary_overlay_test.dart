import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:farefair/services/boundary_overlay_repository.dart';

/// The map overlays are generated data, so they get the same treatment as the
/// fare pack: the test re-reads the bundled assets and proves the polygons
/// cover exactly the province the app claims.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Set<String> lguIds = <String>{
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
  };

  // Province bounds with a small margin: anything outside is a generation bug.
  const double minLng = 125.15;
  const double maxLng = 125.80;
  const double minLat = 8.60;
  const double maxLat = 9.50;

  Map<String, Object?> read(String payload) =>
      (jsonDecode(payload) as Map).cast<String, Object?>();

  List<Map<String, Object?>> featuresOf(
    Map<String, Object?> doc,
  ) => <Map<String, Object?>>[
    for (final dynamic entry in (doc['features'] as List<dynamic>? ?? const []))
      (entry as Map).cast<String, Object?>(),
  ];

  void checkCoordinates(Object? coordinates) {
    if (coordinates is! List || coordinates.isEmpty) {
      fail('empty coordinate list');
    }
    if (coordinates.first is num) {
      final double lng = (coordinates[0] as num).toDouble();
      final double lat = (coordinates[1] as num).toDouble();
      expect(lng, inInclusiveRange(minLng, maxLng), reason: 'longitude $lng');
      expect(lat, inInclusiveRange(minLat, maxLat), reason: 'latitude $lat');
      return;
    }
    for (final Object? part in coordinates) {
      checkCoordinates(part);
    }
  }

  test('the LGU overlay carries all 12 province polygons', () async {
    final Map<String, Object?> doc = read(
      await rootBundle.loadString(BoundaryOverlayRepository.lguAsset),
    );
    final List<Map<String, Object?>> features = featuresOf(doc);

    expect(features.length, 12);
    expect(
      features
          .map((row) => (row['properties'] as Map)['lgu_id'])
          .cast<String>()
          .toSet(),
      lguIds,
    );
    expect(doc['attribution'], contains('NAMRIA'));
    expect(doc['attribution'], contains('CC BY-IGO'));

    final Set<String> pcodes = <String>{};
    for (final Map<String, Object?> feature in features) {
      final Map<String, Object?> properties = (feature['properties'] as Map)
          .cast<String, Object?>();
      final Map<String, Object?> geometry = (feature['geometry'] as Map)
          .cast<String, Object?>();
      expect(properties['name'], isNotEmpty);
      expect(properties['lgu_class'], anyOf('city', 'municipality'));
      expect(properties['pcode'], startsWith('PH16002'));
      expect(pcodes.add(properties['pcode']! as String), isTrue);
      expect(
        geometry['type'],
        anyOf('Polygon', 'MultiPolygon'),
        reason: '${properties['lgu_id']} is not a polygon',
      );
      checkCoordinates(geometry['coordinates']);
    }

    final Map<String, Object?> cabadbaran = features.firstWhere(
      (row) => (row['properties'] as Map)['lgu_id'] == 'cabadbaran',
    );
    expect((cabadbaran['properties'] as Map)['is_focus_city'], isTrue);
    expect((cabadbaran['properties'] as Map)['has_fare_schedule'], isTrue);
  });

  test('the barangay overlay is exactly Cabadbaran\'s 31 barangays', () async {
    final Map<String, Object?> doc = read(
      await rootBundle.loadString(BoundaryOverlayRepository.barangayAsset),
    );
    final List<Map<String, Object?>> features = featuresOf(doc);
    expect(features.length, 31);

    final Set<String> names = <String>{};
    for (final Map<String, Object?> feature in features) {
      final Map<String, Object?> properties = (feature['properties'] as Map)
          .cast<String, Object?>();
      final Map<String, Object?> geometry = (feature['geometry'] as Map)
          .cast<String, Object?>();
      expect(properties['lgu_id'], 'cabadbaran');
      expect(properties['lgu_name'], 'Cabadbaran City');
      expect(properties['name'], isNotEmpty);
      expect(properties['pcode'], startsWith('PH1600203'));
      expect(names.add(properties['name']! as String), isTrue);
      expect(geometry['type'], anyOf('Polygon', 'MultiPolygon'));
      checkCoordinates(geometry['coordinates']);
    }

    expect(names, contains('Poblacion 1'));
    expect(names, contains('Antonio Luna'));
    expect(
      features.where(
        (row) => (row['properties'] as Map)['is_poblacion'] == true,
      ),
      isNotEmpty,
    );
  });

  test('no overlay feature is Lake Mainit or another LGU', () async {
    for (final String asset in <String>[
      BoundaryOverlayRepository.lguAsset,
      BoundaryOverlayRepository.barangayAsset,
    ]) {
      final Map<String, Object?> doc = read(await rootBundle.loadString(asset));
      for (final Map<String, Object?> feature in featuresOf(doc)) {
        final Map<String, Object?> properties = (feature['properties'] as Map)
            .cast<String, Object?>();
        expect(properties['lgu_id'], isNot('mainit_lake'));
        expect(
          properties.values.whereType<String>().join(' ').toLowerCase(),
          isNot(contains('mainit')),
          reason: asset,
        );
      }
    }
  });

  test('the repository memoizes the parsed overlay pack', () async {
    final BoundaryOverlays? first = await BoundaryOverlayRepository.instance
        .load();
    final BoundaryOverlays? second = await BoundaryOverlayRepository.instance
        .load();

    expect(first, isNotNull);
    expect(first!.lguCount, 12);
    expect(first.barangayCount, 31);
    expect(first.attribution, contains('NAMRIA'));
    expect(first.lguGeoJson, contains('FeatureCollection'));
    expect(identical(first, second), isTrue);
    expect(BoundaryOverlayRepository.instance.cached, same(first));
  });

  test('the drawn overlay is simplified without losing any feature', () async {
    final BoundaryOverlays? overlays = await BoundaryOverlayRepository.instance
        .load();
    expect(overlays, isNotNull);

    int countPoints(Object? coordinates) {
      if (coordinates is! List || coordinates.isEmpty) return 0;
      if (coordinates.first is num) return 1;
      int total = 0;
      for (final Object? part in coordinates) {
        total += countPoints(part);
      }
      return total;
    }

    final Map<String, Object?> raw = read(
      await rootBundle.loadString(BoundaryOverlayRepository.lguAsset),
    );
    final Map<String, Object?> drawn = read(overlays!.lguGeoJson);
    final List<Map<String, Object?>> drawnFeatures = featuresOf(drawn);
    expect(drawnFeatures.length, 12);
    expect(drawn['attribution'], raw['attribution']);

    int rawPoints = 0;
    int drawnPoints = 0;
    for (final Map<String, Object?> feature in featuresOf(raw)) {
      rawPoints += countPoints((feature['geometry'] as Map)['coordinates']);
    }
    for (final Map<String, Object?> feature in drawnFeatures) {
      final Map<String, Object?> geometry = (feature['geometry'] as Map)
          .cast<String, Object?>();
      checkCoordinates(geometry['coordinates']);
      drawnPoints += countPoints(geometry['coordinates']);
      final Map<String, Object?> properties = (feature['properties'] as Map)
          .cast<String, Object?>();
      expect(properties['pcode'], startsWith('PH16002'));
      expect(properties['is_focus_city'], isA<bool>());
    }

    // The survey-grade pack is 24k vertices; the drawn copy keeps well under
    // half of them so Mapbox's wide-line tessellation stays affordable.
    expect(rawPoints, greaterThan(20000));
    expect(drawnPoints, lessThan(rawPoints ~/ 2));

    final Map<String, Object?> rawBarangays = read(
      await rootBundle.loadString(BoundaryOverlayRepository.barangayAsset),
    );
    final Map<String, Object?> drawnBarangays = read(overlays.barangayGeoJson);
    expect(featuresOf(drawnBarangays).length, 31);
    expect(drawnBarangays['attribution'], rawBarangays['attribution']);
  });
}
