import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;

enum OfflineMapPhase { idle, checking, downloading, ready, failed }

@immutable
class OfflineMapState {
  const OfflineMapState(this.phase, {this.progress = 0, this.message = ''});

  final OfflineMapPhase phase;
  final double progress;
  final String message;

  bool get isReady => phase == OfflineMapPhase.ready;
  bool get isWorking =>
      phase == OfflineMapPhase.checking || phase == OfflineMapPhase.downloading;
}

/// Keeps Agusan del Norte readable when the phone has no signal.
///
/// Mapbox stores the style resources and vector tiles in its TileStore. The
/// app asks for the province once, then the native map reads the same store
/// first. Online tiles still fill in when the region has not covered a zoom.
class OfflineMapService {
  OfflineMapService._();

  static final OfflineMapService instance = OfflineMapService._();

  static const String regionId = 'agusan-del-norte';
  static const String styleUri = MapboxStyles.MAPBOX_STREETS;

  // Bounds of the 12-LGU GeoJSON, with a small margin so coastal barangays and
  // the Cabadbaran approaches are included.
  static const double minLat = 8.68;
  static const double maxLat = 9.48;
  static const double minLng = 125.19;
  static const double maxLng = 125.78;

  final ValueNotifier<OfflineMapState> state = ValueNotifier<OfflineMapState>(
    const OfflineMapState(OfflineMapPhase.idle),
  );

  bool _started = false;

  /// Starts the one-time province download. Safe to call on every map open.
  Future<void> ensureDownloaded() async {
    if (_started) return;
    // The host test VM has no Mapbox platform instance; the map itself falls
    // back to the painted basemap there.
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    _started = true;
    state.value = const OfflineMapState(
      OfflineMapPhase.checking,
      message: 'Checking the offline map…',
    );

    try {
      // Read from downloaded packs first, then fall back to the network.
      MapboxMapsOptions.setTileStoreUsageMode(
        TileStoreUsageMode.READ_AND_UPDATE,
      );

      final OfflineManager manager = await OfflineManager.create();
      final TileStore store = await TileStore.createDefault();

      if (await _regionComplete(store)) {
        state.value = const OfflineMapState(
          OfflineMapPhase.ready,
          progress: 1,
          message: 'Agusan del Norte offline map ready',
        );
        return;
      }

      state.value = const OfflineMapState(
        OfflineMapPhase.downloading,
        progress: 0.01,
        message: 'Preparing the offline map…',
      );

      await _loadStylePack(manager);
      await _loadRegion(store);

      state.value = const OfflineMapState(
        OfflineMapPhase.ready,
        progress: 1,
        message: 'Agusan del Norte offline map ready',
      );
    } catch (error) {
      debugPrint('[offline-map] $error');
      state.value = OfflineMapState(
        OfflineMapPhase.failed,
        message: 'Offline map unavailable: $error',
      );
      // Let the next map open try again instead of locking the failure in.
      _started = false;
    }
  }

  Future<bool> _regionComplete(TileStore store) async {
    try {
      final TileRegion region = await store.tileRegion(regionId);
      return region.requiredResourceCount > 0 &&
          region.completedResourceCount >= region.requiredResourceCount;
    } catch (_) {
      return false;
    }
  }

  Future<void> _loadStylePack(OfflineManager manager) async {
    StylePack? existing;
    try {
      existing = await manager.stylePack(styleUri);
    } catch (_) {
      existing = null;
    }
    if (existing != null &&
        existing.requiredResourceCount > 0 &&
        existing.completedResourceCount >= existing.requiredResourceCount) {
      return;
    }

    await manager.loadStylePack(
      styleUri,
      StylePackLoadOptions(
        glyphsRasterizationMode:
            GlyphsRasterizationMode.IDEOGRAPHS_RASTERIZED_LOCALLY,
        acceptExpired: true,
      ),
      (StylePackLoadProgress progress) {
        final int required = progress.requiredResourceCount;
        final double ratio = required <= 0
            ? 0
            : progress.completedResourceCount / required;
        state.value = OfflineMapState(
          OfflineMapPhase.downloading,
          progress: 0.02 + ratio * 0.08,
          message: 'Downloading map style…',
        );
      },
    );
  }

  Future<void> _loadRegion(TileStore store) async {
    await store.loadTileRegion(
      regionId,
      TileRegionLoadOptions(
        geometry: _agusanGeometry(),
        descriptorsOptions: <TilesetDescriptorOptions>[
          TilesetDescriptorOptions(styleURI: styleUri, minZoom: 0, maxZoom: 14),
        ],
        metadata: <String?, Object?>{'name': 'Agusan del Norte'},
        acceptExpired: true,
        networkRestriction: NetworkRestriction.NONE,
      ),
      (TileRegionLoadProgress progress) {
        final int required = progress.requiredResourceCount;
        final double ratio = required <= 0
            ? 0
            : progress.completedResourceCount / required;
        state.value = OfflineMapState(
          OfflineMapPhase.downloading,
          progress: 0.10 + ratio * 0.90,
          message:
              'Saving Agusan del Norte offline · ${(ratio * 100).round()}%',
        );
      },
    );
  }

  Map<String?, Object?> _agusanGeometry() {
    return <String?, Object?>{
      'type': 'Polygon',
      'coordinates': <List<List<double>>>[
        <List<double>>[
          <double>[minLng, minLat],
          <double>[maxLng, minLat],
          <double>[maxLng, maxLat],
          <double>[minLng, maxLat],
          <double>[minLng, minLat],
        ],
      ],
    };
  }
}
