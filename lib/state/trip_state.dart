import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/city_profile.dart';
import '../models/trip_record.dart';
import '../models/vehicle_type.dart';
import '../services/city_registry.dart';
import '../services/fare_instrument_catalog.dart';
import '../services/fare_policy_view.dart';
import '../services/fare_reference_repository.dart';
import '../services/sync_service.dart';
import '../services/trip_history_store.dart';
import '../services/survey_mode.dart';

/// App-wide trip configuration + fare computation state.
///
/// Behind-the-scenes data flow: the active city's dataset (fare matrices,
/// fare policy, demo route, ordinances) is provided by [CityRegistry] —
/// compiled-in defaults serve from frame one, then the asset-backed catalog
/// loads and swaps in (identical data in the normal case, so the user never
/// sees a difference). Switching cities via the selector re-resolves every
/// fare rule from the newly selected city's dataset.
class TripState extends ChangeNotifier {
  TripState({Duration? historySyncInterval}) {
    _profile = CityRegistry.instance.activeProfile;
    _rebuildVehicleFares();
    _selectedVehicle = vehicleWithCityFares(VehicleInfo.allVehicles.first.id);
    // Warm the asset-backed city catalog; apply it behind the scenes once
    // it arrives. Compiled defaults mirror the bundled files, so the swap
    // is invisible to the user.
    CityRegistry.instance.ensureLoaded().then((_) => _onRegistryReady());
    // The audience switch re-prices the tricycle: drivers read the 24 Sept
    // 2026 board matrix, LGU personnel the 2020 ordinance.
    SurveyModeStore.mode.addListener(_onSurveyModeChanged);
    // A published seed can replace the commuter table and its tariff. Reload
    // the reference at startup and rebuild the vehicle fares when it lands.
    FareReferenceRepository.instance.revision.addListener(
      _onFareReferenceChanged,
    );
    unawaited(FareReferenceRepository.instance.load());
    // Rehydrate the saved trip history after the first frame.
    unawaited(_restoreHistory());
    // Half-second reconciler: every local trip is checked against the
    // database, and only the ids it does not hold are queued for upload.
    // Off by default so unit/widget tests never inherit a live timer; the app
    // starts it at the composition root.
    if (historySyncInterval != null) {
      _historySyncTimer = Timer.periodic(
        historySyncInterval,
        (_) => unawaited(SyncService.instance.reconcileHistory(_tripHistory)),
      );
    }
  }

  void _onSurveyModeChanged() {
    if (_isDisposed) return;
    _rebuildVehicleFares();
    _selectedVehicle = vehicleWithCityFares(_selectedVehicle.id);
    notifyListeners();
  }

  void _onFareReferenceChanged() {
    if (_isDisposed) return;
    _rebuildVehicleFares();
    _selectedVehicle = vehicleWithCityFares(_selectedVehicle.id);
    notifyListeners();
  }

  bool _isDisposed = false;
  Timer? _historySyncTimer;

  // ── Active city (dataset-driven) ─────────────────────────────────────
  late CityProfile _profile;

  /// The active city's full dataset (identity, fare policy, vehicle fare
  /// matrix, demo route, ordinances, provenance).
  CityProfile get cityProfile => _profile;

  /// Selected city display name (the city-selector sheet's key).
  String get selectedCity => _profile.displayName;

  void setSelectedCity(String city) {
    final CityProfile? match = CityRegistry.instance.profileByDisplayName(city);
    if (match == null || match.id == _profile.id) return;
    _profile = match;
    _rebuildVehicleFares();
    _ensureSelectedVehicleInScope();
    notifyListeners();
  }

  // ── Vehicle selection (priced with the active city's fares) ─────────
  Map<String, VehicleInfo> _vehiclesById = const <String, VehicleInfo>{};
  late VehicleInfo _selectedVehicle;

  /// Currently selected vehicle, priced with the active city's fares.
  VehicleInfo get selectedVehicle => _selectedVehicle;

  void selectVehicle(VehicleInfo vehicle) {
    // The active dataset decides which classes carry a tariff. A class the
    // city marks inactive (for Agusan del Norte: habal-habal, extended
    // habal-habal, motorela, trisikad, bao-bao) cannot be selected.
    if (!isVehicleInScope(vehicle.id)) return;
    _selectedVehicle = vehicle;
    notifyListeners();
  }

  /// Whether the active city dataset prices [vehicleId]. Vehicles with no
  /// profile row are treated as in scope (other LGUs ship partial datasets).
  bool isVehicleInScope(String vehicleId) {
    // Anything outside the bundled catalog (the tricycle) is out of scope,
    // whatever a dataset may still list.
    if (!VehicleInfo.allVehicles.any((VehicleInfo v) => v.id == vehicleId)) {
      return false;
    }
    return _profile.fareFor(vehicleId)?.active ?? true;
  }

  /// The [VehicleInfo] for [vehicleId] with the active city's fare matrix
  /// applied (falls back to the compiled-in defaults when the city dataset
  /// does not override that vehicle).
  VehicleInfo vehicleWithCityFares(String vehicleId) =>
      _vehiclesById[vehicleId] ?? VehicleInfo.getById(vehicleId);

  /// Full vehicle catalog with the active city's fares applied (catalog
  /// order preserved). Classes the city marks inactive are omitted: in
  /// Cabadbaran this is the tricycle plus the four verified LTFRB road
  /// classes, with no habal-habal, motorela, trisikad or bao-bao.
  List<VehicleInfo> get cityVehicles => <VehicleInfo>[
    for (final VehicleInfo v in VehicleInfo.allVehicles)
      if (isVehicleInScope(v.id)) vehicleWithCityFares(v.id),
  ];

  void _ensureSelectedVehicleInScope() {
    if (isVehicleInScope(_selectedVehicle.id)) {
      _selectedVehicle = vehicleWithCityFares(_selectedVehicle.id);
      return;
    }
    final List<VehicleInfo> inScope = cityVehicles;
    if (inScope.isNotEmpty) _selectedVehicle = inScope.first;
  }

  void _rebuildVehicleFares() {
    _vehiclesById = <String, VehicleInfo>{
      for (final VehicleInfo v in VehicleInfo.allVehicles)
        v.id: _applyCityFares(v),
    };
    final VehicleInfo? trike = _vehiclesById['tricycle'];
    if (trike != null) {
      final FareInstrumentProfile instrument =
          SurveyModeStore.mode.value.isDriver
          ? FareInstrumentCatalog.commuter
          : FareInstrumentCatalog.lgu;
      _vehiclesById = <String, VehicleInfo>{
        ..._vehiclesById,
        'tricycle': VehicleInfo(
          category: trike.category,
          id: trike.id,
          name: trike.name,
          tag: trike.tag,
          description: trike.description,
          icon: trike.icon,
          baseFare: instrument.minimumRegular,
          baseDistanceKm: 1,
          perKmRate: instrument.perKmBeyondPoblacion ?? 0,
          minFare: instrument.minimumRegular,
          maxCustomary: instrument.maxCustomary,
          typicalCapacity: trike.typicalCapacity,
          regulationMatrix: instrument.regulationMatrix,
        ),
      };
    }
  }

  VehicleInfo _applyCityFares(VehicleInfo base) {
    final VehicleFareProfile? fares = _profile.fareFor(base.id);
    return fares == null ? base : fares.applyTo(base);
  }

  void _onRegistryReady() {
    if (_isDisposed) return;
    // Adopt the asset-backed instance of the currently selected city
    // (identical content — keeps every consumer on registry data).
    final CityProfile? updated = CityRegistry.instance.profileByDisplayName(
      selectedCity,
    );
    if (updated != null) {
      _profile = updated;
      _rebuildVehicleFares();
      _ensureSelectedVehicleInScope();
    }
    notifyListeners();
  }

  // ── Passenger configuration (bounds from the city fare policy) ──────
  int _passengerCount = 1;
  int get passengerCount => _passengerCount;
  int get minPassengers => _profile.farePolicy.minPassengers;
  int get maxPassengers => _profile.farePolicy.maxPassengers;

  bool _isDiscounted = true; // Student / Senior / PWD default true
  bool get isDiscounted => _isDiscounted;

  void setPassengerCount(int count) {
    final FarePolicy policy = _profile.farePolicy;
    if (count >= policy.minPassengers && count <= policy.maxPassengers) {
      _passengerCount = count;
      notifyListeners();
    }
  }

  void incrementPassengers() {
    if (_passengerCount < _profile.farePolicy.maxPassengers) {
      _passengerCount++;
      notifyListeners();
    }
  }

  void decrementPassengers() {
    if (_passengerCount > _profile.farePolicy.minPassengers) {
      _passengerCount--;
      notifyListeners();
    }
  }

  void toggleDiscount(bool value) {
    _isDiscounted = value;
    notifyListeners();
  }

  // ── Fare computation (rules from the city fare policy + fare matrix) ─
  Map<String, double> calculateFareRange(double distanceKm) {
    final v = _selectedVehicle;
    final FarePolicy policy = _profile.farePolicy;
    final FarePolicyView rules = FarePolicyView.of(
      _profile,
      driverMode: SurveyModeStore.mode.value.isDriver,
    );
    double baseRate = v.baseFare;

    if (distanceKm > v.baseDistanceKm) {
      baseRate += (distanceKm - v.baseDistanceKm) * v.perKmRate;
    }

    double computedFare = baseRate * _passengerCount;

    if (_isDiscounted) {
      computedFare *= 1.0 - rules.discountRate; // instrument's printed rate
    }

    // Customary leeway
    final minFare = (computedFare * policy.customaryLeewayMin)
        .roundToDouble()
        .clamp(v.minFare, 9999.0);
    final maxFare = (computedFare * policy.customaryLeewayMax)
        .roundToDouble()
        .clamp(minFare + 5, 9999.0);

    return {'min': minFare, 'max': maxFare, 'exact': computedFare};
  }

  // Trip History — only trips explicitly saved from the official fare
  // receipt ever land here (no demo seed records). Records persist across
  // launches via [TripHistoryStore]; the list is restored on startup.
  final List<TripRecord> _tripHistory = [];

  List<TripRecord> get tripHistory => List.unmodifiable(_tripHistory);

  /// Restores the saved history once, off the first frame.
  Future<void> _restoreHistory() async {
    await importLegacyHistory();
  }

  /// Merges every trip still on disk — current history, legacy history and the
  /// old outbox — into the live list, then lets the reconciler push the ones
  /// the database does not hold yet.
  Future<int> importLegacyHistory() async {
    final List<TripRecord> saved = await TripHistoryStore.loadAll();
    if (_isDisposed || saved.isEmpty) return 0;
    // A trip saved while the file was loading wins the head of the list.
    final Set<String> liveIds = <String>{
      for (final TripRecord trip in _tripHistory) trip.id,
    };
    final List<TripRecord> added = saved
        .where((TripRecord trip) => !liveIds.contains(trip.id))
        .toList(growable: false);
    if (added.isEmpty) return 0;
    _tripHistory.addAll(added);
    _tripHistory.sort(
      (TripRecord a, TripRecord b) => b.timestamp.compareTo(a.timestamp),
    );
    notifyListeners();
    await TripHistoryStore.save(_tripHistory);
    unawaited(SyncService.instance.reconcileHistory(_tripHistory));
    return added.length;
  }

  void addTrip(TripRecord trip) {
    _tripHistory.insert(0, trip);
    notifyListeners();
    unawaited(TripHistoryStore.save(_tripHistory));
  }

  void clearHistory() {
    _tripHistory.clear();
    notifyListeners();
    unawaited(TripHistoryStore.clear());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _historySyncTimer?.cancel();
    SurveyModeStore.mode.removeListener(_onSurveyModeChanged);
    FareReferenceRepository.instance.revision.removeListener(
      _onFareReferenceChanged,
    );
    super.dispose();
  }
}
