import 'package:farefair/utils/style_layer_order.dart';
import 'package:flutter_test/flutter_test.dart';

/// A condensed but order-faithful slice of Mapbox Streets v12: the arrow
/// symbols come early, then a long run of roads, ferries and buildings, and
/// only at the end the pure label block.
List<Object?> _streetsLikeStyle() {
  final List<Object?> layers = <Object?>[
    <String, Object?>{'id': 'background', 'type': 'background'},
    <String, Object?>{'id': 'water', 'type': 'fill'},
    <String, Object?>{'id': 'tunnel-primary', 'type': 'line'},
    <String, Object?>{'id': 'tunnel-oneway-arrow-blue', 'type': 'symbol'},
    <String, Object?>{'id': 'tunnel-oneway-arrow-white', 'type': 'symbol'},
    <String, Object?>{'id': 'ferry', 'type': 'line'},
  ];
  for (int i = 0; i < 60; i++) {
    layers.add(<String, Object?>{'id': 'road-$i', 'type': 'line'});
  }
  layers.addAll(<Object?>[
    <String, Object?>{'id': 'building', 'type': 'fill'},
    <String, Object?>{'id': 'building-entrance', 'type': 'symbol'},
    <String, Object?>{'id': 'road-label', 'type': 'symbol'},
    <String, Object?>{'id': 'place-city-label', 'type': 'symbol'},
  ]);
  return layers;
}

void main() {
  group('firstLabelBlockLayerId', () {
    test('skips the early oneway arrows used by Streets basemaps', () {
      final List<Object?> layers = _streetsLikeStyle();
      expect(firstLabelBlockLayerId(layers), 'building-entrance');
    });

    test('puts the overlays above every road and building', () {
      final List<Object?> layers = _streetsLikeStyle();
      final int? index = labelBlockIndex(
        layers,
        firstLabelBlockLayerId(layers),
      );
      expect(index, isNotNull);
      final Iterable<Object?> above = layers.skip(index!);
      // Everything the overlays would otherwise be hidden behind is below.
      final List<String> below = layers
          .take(index)
          .map((Object? l) => (l as Map<Object?, Object?>)['id'] as String)
          .toList();
      expect(below, contains('road-0'));
      expect(below, contains('road-59'));
      expect(below, contains('building'));
      // Arrow symbols may stay below the overlays; that is safe.
      expect(below, contains('tunnel-oneway-arrow-blue'));
      // Every layer above the anchor is a label, so nothing paints over the
      // boundaries except text.
      for (final Object? layer in above) {
        expect((layer as Map<Object?, Object?>)['type'], 'symbol');
      }
      expect(
        above.map((Object? l) => (l as Map<Object?, Object?>)['id']),
        contains('road-label'),
      );
    });

    test('prefers the trailing label block even when labels interleave', () {
      final List<Object?> layers = <Object?>[
        <String, Object?>{'id': 'road', 'type': 'line'},
        <String, Object?>{'id': 'road-label', 'type': 'symbol'},
        <String, Object?>{'id': 'bridge', 'type': 'line'},
        <String, Object?>{'id': 'poi-label', 'type': 'symbol'},
      ];
      // Anchoring below the trailing `poi-label` keeps the bridge under the
      // overlays; anchoring on the first label would leave it on top.
      expect(firstLabelBlockLayerId(layers), 'poi-label');
      expect(labelBlockIndex(layers, 'poi-label'), 3);
    });

    test('falls back to the first symbol when the style ends on geometry', () {
      final List<Object?> layers = <Object?>[
        <String, Object?>{'id': 'road', 'type': 'line'},
        <String, Object?>{'id': 'road-label', 'type': 'symbol'},
        <String, Object?>{'id': 'bridge', 'type': 'line'},
      ];
      expect(firstLabelBlockLayerId(layers), 'road-label');
    });

    test('returns null for symbol-free or malformed styles', () {
      expect(firstLabelBlockLayerId(<Object?>[]), isNull);
      expect(
        firstLabelBlockLayerId(<Object?>[
          <String, Object?>{'id': 'road', 'type': 'line'},
        ]),
        isNull,
      );
      expect(firstLabelBlockLayerId(<Object?>['nope', 42, null]), isNull);
    });
  });
}
