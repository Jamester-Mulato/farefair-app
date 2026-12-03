/// Style-order helpers shared by the Mapbox overlay code and its tests.
library;

/// Returns the id of the first layer in a style's trailing run of symbol
/// (label) layers, or `null` when the style has no usable symbol layer.
///
/// Mapbox Streets and the other basemaps do **not** start their symbol block
/// at their first symbol layer: Streets v12 opens with
/// `tunnel-oneway-arrow-blue` at layer 36 of 134 and then stacks ~66 road,
/// ferry, bridge and building layers on top of it. Anything inserted below
/// that first arrow gets painted over segment by segment, so polygons look
/// faded and their outlines look like they stop mid-territory.
///
/// The trailing run is the point after which the style only draws labels, so
/// overlays inserted there sit above roads and buildings while every place,
/// road and water label still wins over them.
///
/// Styles that interleave symbols (rare, custom styles) fall back to their
/// first symbol layer.
String? firstLabelBlockLayerId(List<Object?> layers) {
  String? layerIdOf(Object? layer, String type) {
    if (layer is Map && layer['type'] == type) {
      final Object? id = layer['id'];
      if (id is String && id.isNotEmpty) return id;
    }
    return null;
  }

  if (layers.isEmpty) return null;

  String? trailing;
  for (int i = layers.length - 1; i >= 0; i--) {
    final String? id = layerIdOf(layers[i], 'symbol');
    if (id == null) break;
    trailing = id;
  }
  if (trailing != null) return trailing;

  for (final Object? layer in layers) {
    final String? id = layerIdOf(layer, 'symbol');
    if (id != null) return id;
  }
  return null;
}

/// The index the overlay layers occupy once inserted below [anchorId].
///
/// Exposed for tests: every non-symbol layer before this index is below the
/// overlays (so it cannot paint over them).
int? labelBlockIndex(List<Object?> layers, String? anchorId) {
  if (anchorId == null) return null;
  for (int i = 0; i < layers.length; i++) {
    final Object? layer = layers[i];
    if (layer is Map && layer['id'] == anchorId) return i;
  }
  return null;
}
