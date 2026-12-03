import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

import '../models/city_profile.dart';
import '../models/fare_ordinance.dart';
import '../models/vehicle_type.dart';
import 'location_tracking_service.dart';

/// Central catalog of deployable city datasets.
///
/// Everything about a city — its fare matrices, fare policy, ordinances,
/// demo route and geographic anchors — ships as a JSON data file under
/// assets/data/cities/, declared in assets/data/app_config.json. This
/// registry loads those files once (parsing off the main isolate via
/// compute()), exposes them through synchronous accessors backed by
/// compiled-in defaults, and re-anchors the deterministic GPS simulator
/// to the active city's corridor.
///
/// Scalability contract:
///  * Switching the app's focus city is a one-line `activeCityId` change
///    in app_config.json.
///  * Adding a city is one new JSON file plus one config entry.
///  * Replacing placeholder fares with official LGU data is a data-file
///    edit (flip `provisional` to false and update the numbers) — zero
///    code changes, zero UI changes.
class CityRegistry {
  CityRegistry._();

  static final CityRegistry instance = CityRegistry._();

  static const String configAssetPath = 'assets/data/app_config.json';

  CityProfile? _activeProfile;
  List<CityProfile> _assetProfiles = const <CityProfile>[];
  bool _loaded = false;
  Future<void>? _loading;

  /// The app's active (focus) city. Serves the compiled-in Cabadbaran
  /// default until the asset-backed catalog loads — identical data, so
  /// the swap is invisible to the user.
  CityProfile get activeProfile =>
      _activeProfile ?? CityProfile.cabadbaranDefault;

  /// All deployable cities in selector order: the active city first, then
  /// candidates in config order (mirrored by the compiled identity
  /// catalog before assets load).
  List<CityProfile> get allCities {
    if (_loaded && _assetProfiles.isNotEmpty) {
      return _assetProfiles;
    }
    // Pre-load catalog: the full compiled active default plus
    // identity-synthesized candidates keep the selector complete from
    // frame one.
    return <CityProfile>[
      CityProfile.cabadbaranDefault,
      for (final CityIdentity identity in bundledCityIdentities)
        if (identity.id != CityProfile.cabadbaranDefault.id)
          _fallbackFor(identity),
    ];
  }

  CityProfile? profileByDisplayName(String displayName) {
    for (final CityProfile profile in allCities) {
      if (profile.displayName == displayName) return profile;
    }
    return null;
  }

  CityProfile? profileById(String id) {
    for (final CityProfile profile in allCities) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  /// Loads (once) and applies the asset-backed catalog. Any failure keeps
  /// the compiled-in defaults — the app never depends on the asset bundle
  /// to function.
  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final String configRaw = await rootBundle.loadString(configAssetPath);
      final Map<String, Object?> config =
          await compute(_parseJsonObject, configRaw);

      final String? activeCityId = config['activeCityId'] as String?;
      final List<dynamic> entries =
          config['cities'] as List<dynamic>? ?? const <dynamic>[];

      final List<CityProfile> profiles = <CityProfile>[];
      for (final dynamic entry in entries) {
        final Map<String, Object?> cityEntry =
            (entry as Map).cast<String, Object?>();
        final String? asset = cityEntry['asset'] as String?;
        if (asset == null || asset.isEmpty) continue;
        final String raw = await rootBundle.loadString(asset);
        profiles.add(await compute(_parseCityProfile, raw));
      }
      if (profiles.isEmpty) return;

      _assetProfiles = profiles;

      CityProfile? active;
      if (activeCityId != null) {
        for (final CityProfile profile in profiles) {
          if (profile.id == activeCityId) {
            active = profile;
            break;
          }
        }
      }
      _activeProfile = active ?? profiles.first;
      _loaded = true;

      // Re-anchor the deterministic GPS simulator to the active city's
      // corridor (test-harness fallback only; devices always use live GPS).
      final List<(double, double)>? corridor =
          _activeProfile!.simulatorCorridor;
      if (corridor != null) {
        LocationTrackingService.setSimulationCorridor(corridor);
      }
    } catch (_) {
      // Asset bundle unavailable (plain host-side unit harnesses, tooling):
      // compiled-in defaults keep every consumer functional.
    }
  }

  /// Synthesizes a minimal candidate profile from a bundled identity: the
  /// compiled default fare table and the sample ordinance catalog. Only
  /// used before the asset catalog loads — each city's JSON file carries
  /// its real dataset.
  CityProfile _fallbackFor(CityIdentity identity) {
    return CityProfile(
      id: identity.id,
      displayName: identity.displayName,
      province: identity.province,
      region: identity.region,
      status: 'candidate',
      centroLabel: identity.centroLabel,
      centerLat: identity.centerLat,
      centerLng: identity.centerLng,
      provenance: const DataProvenance(
        provisional: true,
        source: 'Compiled-in fallback (asset dataset not loaded yet)',
      ),
      farePolicy: const FarePolicy(),
      demoRoute: const DemoRoute(
        originName: 'City Proper',
        destinationName: 'Central Terminal',
        distanceKm: 3.8,
      ),
      vehicles: <VehicleFareProfile>[
        for (final VehicleInfo v in VehicleInfo.allVehicles)
          VehicleFareProfile(
            vehicleId: v.id,
            baseFare: v.baseFare,
            baseDistanceKm: v.baseDistanceKm,
            perKmRate: v.perKmRate,
            minFare: v.minFare,
            maxCustomary: v.maxCustomary,
            typicalCapacity: v.typicalCapacity,
            regulationMatrix: v.regulationMatrix,
          ),
      ],
      ordinances: FareOrdinance.sampleOrdinances,
    );
  }
}

/// Isolate entry points (top-level functions for compute()).
Map<String, Object?> _parseJsonObject(String raw) =>
    (jsonDecode(raw) as Map).cast<String, Object?>();

CityProfile _parseCityProfile(String raw) =>
    CityProfile.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());

