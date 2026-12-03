import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/admin_credentials.dart';
import '../auth/admin_session.dart';
import '../auth/admin_sha256.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../platform/admin_storage.dart';

enum AdminRoute {
  overview('Overview', 'Network health, fare coverage and recent activity.'),
  cities('Cities', 'Every LGU-replaceable dataset bundled with the app.'),
  fares('Fare Matrix', 'Base fares, covered distance and per-kilometre rates.'),
  ordinances('Ordinances', 'Fare ordinances and provisional tariff guides.'),
  trips('Trip Records', 'Estimates recorded across the network in the last seven days.'),
  audit('Audit Log', 'Sign-ins and dataset changes recorded in this browser.'),
  settings('Settings', 'Dataset source, seeded accounts and local workspace.');

  const AdminRoute(this.title, this.subtitle);

  final String title;
  final String subtitle;
}

enum CityStatusFilter { all, active, candidate, provisional }

enum ToastKind { success, error, info }

class AdminToast {
  AdminToast(this.message, this.kind);

  final String message;
  final ToastKind kind;
  final DateTime id = DateTime.now();
}

class LoginResult {
  const LoginResult({this.error, this.locked = false});

  final String? error;
  final bool locked;

  bool get ok => error == null;
}

class FareDraft {
  FareDraft({
    required this.baseFare,
    required this.baseDistanceKm,
    required this.perKmRate,
    required this.minFare,
    required this.maxCustomary,
    required this.typicalCapacity,
    required this.active,
  });

  factory FareDraft.fromTariff(VehicleTariff tariff) => FareDraft(
        baseFare: _numberText(tariff.baseFare),
        baseDistanceKm: _numberText(tariff.baseDistanceKm),
        perKmRate: _numberText(tariff.perKmRate),
        minFare: _numberText(tariff.minFare),
        maxCustomary: _numberText(tariff.maxCustomary),
        typicalCapacity: tariff.typicalCapacity.toString(),
        active: tariff.active,
      );

  String baseFare;
  String baseDistanceKm;
  String perKmRate;
  String minFare;
  String maxCustomary;
  String typicalCapacity;
  bool active;

  static String _numberText(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  bool matches(VehicleTariff tariff) =>
      _asNumber(baseFare) == tariff.baseFare &&
      _asNumber(baseDistanceKm) == tariff.baseDistanceKm &&
      _asNumber(perKmRate) == tariff.perKmRate &&
      _asNumber(minFare) == tariff.minFare &&
      _asNumber(maxCustomary) == tariff.maxCustomary &&
      _asNumber(typicalCapacity) == tariff.typicalCapacity &&
      active == tariff.active;

  static double _asNumber(String text) => double.tryParse(text.trim()) ?? double.nan;

  VehiclePatch toPatch() => VehiclePatch(
        baseFare: _asNumber(baseFare),
        baseDistanceKm: _asNumber(baseDistanceKm),
        perKmRate: _asNumber(perKmRate),
        minFare: _asNumber(minFare),
        maxCustomary: _asNumber(maxCustomary),
        typicalCapacity: _asNumber(typicalCapacity).round(),
        active: active,
      );

  /// Returns an error message, or null when the draft is valid.
  String? validate() {
    final fields = <String, String>{
      'base fare': baseFare,
      'covered distance': baseDistanceKm,
      'per-kilometre rate': perKmRate,
      'minimum fare': minFare,
      'customary cap': maxCustomary,
      'passenger capacity': typicalCapacity,
    };
    final values = <String, double>{};
    for (final entry in fields.entries) {
      final raw = entry.value.trim();
      final value = double.tryParse(raw);
      if (raw.isEmpty || value == null || !value.isFinite) {
        return 'Enter a valid number for the ${entry.key}.';
      }
      values[entry.key] = value;
    }
    final seats = values['passenger capacity']!;
    if (seats != seats.roundToDouble() || seats < 1 || seats > 30) {
      return 'Passenger capacity must be a whole number between 1 and 30.';
    }
    if (values.values.any((value) => value < 0)) {
      return 'Fare values cannot be negative.';
    }
    if (values['minimum fare']! > values['base fare']!) {
      return 'Minimum fare cannot exceed the base fare.';
    }
    if (values['customary cap']! < values['base fare']!) {
      return 'Customary cap must be at least the base fare.';
    }
    return null;
  }
}

class AdminStore extends ChangeNotifier {
  AdminStore();

  // Session -------------------------------------------------------------
  AdminUser? user;
  AdminSession? session;
  bool verifying = false;

  // Data ----------------------------------------------------------------
  AdminData? data;
  bool loading = true;
  String? dataError;
  List<TripRecord> trips = const <TripRecord>[];

  // Overrides -----------------------------------------------------------
  final Map<String, Map<String, VehiclePatch>> overrides = <String, Map<String, VehiclePatch>>{};
  String? activeCityOverride;

  // Audit ---------------------------------------------------------------
  List<AuditEntry> audit = <AuditEntry>[];

  // Chrome --------------------------------------------------------------
  AdminRoute route = AdminRoute.overview;
  bool sidebarOpen = false;
  final List<AdminToast> toasts = <AdminToast>[];
  DateTime? _lastTouch;

  // Cities --------------------------------------------------------------
  String cityQuery = '';
  CityStatusFilter cityStatus = CityStatusFilter.all;

  // Fares ---------------------------------------------------------------
  String fareCityId = '';
  String fareVehicleId = '';
  FareDraft? fareDraft;
  String? fareError;
  int fareRevision = 0;

  // Ordinances ----------------------------------------------------------
  String ordinanceQuery = '';
  String ordinanceCityId = 'all';

  // Trips ---------------------------------------------------------------
  String tripQuery = '';
  String tripCityId = 'all';
  String tripVehicleId = 'all';
  TripStatus? tripStatus;
  int tripPage = 1;
  static const int tripsPerPage = 10;

  // Audit page ----------------------------------------------------------
  String auditQuery = '';
  String auditActor = 'all';
  int auditPage = 1;
  static const int auditPerPage = 15;

  Timer? _watchTimer;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _watchTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Applies a small state change (usually a filter) and repaints the UI.
  void update(VoidCallback change) {
    change();
    _notify();
  }

  // ---------------------------------------------------------------------
  // Boot
  // ---------------------------------------------------------------------

  Future<void> init() async {
    _restoreAudit();
    _restoreOverrides();

    try {
      final loaded = await AdminDataSource.load();
      data = loaded;
      trips = AdminTrips.build(loaded.cities);
      _ensureFareSelection();
    } catch (error) {
      dataError = error.toString();
    }

    final restored = AdminSessionManager.restore();
    if (restored != null) {
      for (final account in AdminAuth.users) {
        if (account.id == restored.userId) {
          user = account;
          session = restored;
          break;
        }
      }
      if (user != null) {
        route = AdminRoute.overview;
        _startWatch();
      }
    }

    loading = false;
    _notify();
  }

  Future<void> reloadData() async {
    loading = true;
    dataError = null;
    _notify();
    try {
      final loaded = await AdminDataSource.load();
      data = loaded;
      trips = AdminTrips.build(loaded.cities);
      _ensureFareSelection();
    } catch (error) {
      dataError = error.toString();
    }
    loading = false;
    _notify();
    if (dataError == null) toast('Datasets reloaded from the app bundle.');
  }

  void touchSession() {
    if (user == null || session == null) return;
    final now = DateTime.now();
    if (_lastTouch != null && now.difference(_lastTouch!) < const Duration(seconds: 5)) return;
    _lastTouch = now;
    AdminSessionManager.touch(session!);
  }

  void _startWatch() {
    _watchTimer?.cancel();
    _watchTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (user == null) return;
      if (session == null || AdminSessionManager.isExpired(session!)) {
        logout(
          message: 'Your session expired after 30 minutes of inactivity. Please sign in again.',
        );
      }
    });
  }

  // ---------------------------------------------------------------------
  // Auth
  // ---------------------------------------------------------------------

  Future<LoginResult> login(String loginValue, String password) async {
    final lockout = AdminLockout.read();
    if (lockout.isActive) {
      return LoginResult(
        error: 'Too many failed attempts. Try again in ${lockout.remainingSeconds}s.',
        locked: true,
      );
    }

    final trimmed = loginValue.trim();
    if (trimmed.isEmpty || password.isEmpty) {
      return const LoginResult(error: 'Enter both your username and password.');
    }

    verifying = true;
    _notify();
    await Future<void>.delayed(const Duration(milliseconds: 220));

    final account = AdminAuth.findUser(trimmed);
    final record = account?.password ?? AdminAuth.dummyPassword;
    final computed = AdminSha256.iteratedHex(record.salt, password, record.iterations);
    final matches = AdminSha256.constantTimeEquals(computed, record.hash);
    verifying = false;

    if (account == null || !matches) {
      final current = AdminLockout.read();
      final nextCount = current.count + 1;
      if (nextCount >= AdminLockout.maxAttempts) {
        AdminLockout.write(AdminLockout(
          until: DateTime.now().add(AdminLockout.duration),
        ));
        _record(
          'auth.locked',
          'Locked sign-in for 60 seconds after repeated failures for "$trimmed"',
          actorName: trimmed,
          role: 'guest',
        );
        _notify();
        return const LoginResult(
          error: 'Too many failed attempts. Try again in 60s.',
          locked: true,
        );
      }
      AdminLockout.write(AdminLockout(count: nextCount));
      _record(
        'auth.failed',
        'Failed sign-in attempt for "$trimmed"',
        actorName: trimmed,
        role: 'guest',
      );
      _notify();
      final left = AdminLockout.maxAttempts - nextCount;
      return LoginResult(
        error: 'Incorrect username or password. $left attempt${left == 1 ? '' : 's'} remaining.',
      );
    }

    AdminLockout.clear();
    user = account;
    session = AdminSessionManager.issue(account);
    AdminStorage.writeString(AdminKeys.lastUser, account.username);
    _record('auth.login', 'Signed in to the admin console');
    route = AdminRoute.overview;
    _ensureFareSelection();
    _startWatch();
    _notify();
    return const LoginResult();
  }

  void logout({String? message, ToastKind kind = ToastKind.info}) {
    if (user != null) _record('auth.logout', 'Signed out of the admin console');
    user = null;
    session = null;
    AdminSessionManager.clear();
    _watchTimer?.cancel();
    route = AdminRoute.overview;
    fareDraft = null;
    fareVehicleId = '';
    _notify();
    if (message != null) toast(message, kind);
  }

  String get lastUsername => AdminStorage.readString(AdminKeys.lastUser) ?? '';

  AdminLockout get lockout => AdminLockout.read();

  // ---------------------------------------------------------------------
  // Permissions
  // ---------------------------------------------------------------------

  bool can(AdminAction action, {String? cityId}) => AdminAuth.can(user, action, cityId: cityId);

  bool inScope(String cityId) => AdminAuth.inScope(user, cityId);

  String get scopeLabel => user == null
      ? '—'
      : AdminAuth.scopeLabel(user!, data?.cities.length ?? user!.scope.length);

  // ---------------------------------------------------------------------
  // Data access
  // ---------------------------------------------------------------------

  String? get activeCityId {
    final current = data;
    if (current == null) return null;
    final chosen = activeCityOverride;
    if (chosen != null && current.cities.containsKey(chosen)) return chosen;
    if (current.cities.containsKey(current.activeCityId)) return current.activeCityId;
    return current.cities.keys.isEmpty ? null : current.cities.keys.first;
  }

  CityDataset? get activeCity => activeCityId == null ? null : city(activeCityId!);

  CityDataset? city(String id) {
    final base = data?.cities[id];
    if (base == null) return null;
    final patches = overrides[id];
    if (patches == null || patches.isEmpty) return base;
    return base.copyWith(
      vehicles: base.vehicles
          .map((vehicle) => patches[vehicle.vehicleId]?.applyTo(vehicle) ?? vehicle)
          .toList(growable: false),
    );
  }

  List<CityDataset> get sortedCities {
    final current = data;
    if (current == null) return const <CityDataset>[];
    final ids = current.cities.keys.toList()
      ..sort((a, b) {
        final aLive = a == activeCityId ? 0 : 1;
        final bLive = b == activeCityId ? 0 : 1;
        if (aLive != bLive) return aLive.compareTo(bLive);
        return current.cities[a]!.displayName
            .toLowerCase()
            .compareTo(current.cities[b]!.displayName.toLowerCase());
      });
    return ids.map(city).whereType<CityDataset>().toList(growable: false);
  }

  List<VehicleTariff> vehiclesOf(String cityId) => city(cityId)?.vehicles ?? const <VehicleTariff>[];

  VehicleTariff? vehicle(String cityId, String vehicleId) {
    for (final vehicle in vehiclesOf(cityId)) {
      if (vehicle.vehicleId == vehicleId) return vehicle;
    }
    return null;
  }

  bool hasOverride(String cityId, String vehicleId) =>
      overrides[cityId]?.containsKey(vehicleId) ?? false;

  int get overrideCount {
    var total = 0;
    for (final patches in overrides.values) {
      total += patches.length;
    }
    return total;
  }

  int get provisionalCount => sortedCities
      .where((city) => city.provenance.provisional)
      .length;

  int get totalActiveVehicles =>
      sortedCities.fold<int>(0, (sum, city) => sum + city.activeVehicles);

  // ---------------------------------------------------------------------
  // Active city
  // ---------------------------------------------------------------------

  bool setActiveCity(String cityId) {
    if (!can(AdminAction.cityActivate)) return false;
    final target = data?.cities[cityId];
    if (target == null) return false;
    activeCityOverride = cityId;
    _saveOverrides();
    _record('city.activate', 'Set ${target.displayName} as the live dataset', cityId: cityId);
    _notify();
    toast('${target.displayName} is now the live dataset.');
    return true;
  }

  // ---------------------------------------------------------------------
  // Fare editing
  // ---------------------------------------------------------------------

  void _ensureFareSelection() {
    final current = data;
    if (current == null) return;
    final ids = current.cities.keys.toList();
    if (!ids.contains(fareCityId)) {
      fareCityId = activeCityId ?? (ids.isEmpty ? '' : ids.first);
      fareDraft = null;
    }
    final vehicles = vehiclesOf(fareCityId);
    if (!vehicles.any((vehicle) => vehicle.vehicleId == fareVehicleId)) {
      fareVehicleId = vehicles.isEmpty ? '' : vehicles.first.vehicleId;
      fareDraft = null;
    }
    fareDraft ??= _draftForSelection();
  }

  FareDraft? _draftForSelection() {
    final tariff = vehicle(fareCityId, fareVehicleId);
    return tariff == null ? null : FareDraft.fromTariff(tariff);
  }

  FareDraft? ensureDraft() {
    final tariff = vehicle(fareCityId, fareVehicleId);
    if (tariff == null) return null;
    final draft = fareDraft;
    if (draft == null) {
      fareDraft = FareDraft.fromTariff(tariff);
    }
    return fareDraft;
  }

  void selectFareCity(String cityId) {
    fareCityId = cityId;
    final vehicles = vehiclesOf(cityId);
    fareVehicleId = vehicles.isEmpty ? '' : vehicles.first.vehicleId;
    fareDraft = _draftForSelection();
    fareError = null;
    fareRevision += 1;
    _notify();
  }

  void selectFareVehicle(String vehicleId) {
    fareVehicleId = vehicleId;
    fareDraft = _draftForSelection();
    fareError = null;
    fareRevision += 1;
    _notify();
  }

  void updateDraft(FareDraft draft) {
    fareDraft = draft;
    fareError = null;
    _notify();
  }

  bool get draftDirty {
    final tariff = vehicle(fareCityId, fareVehicleId);
    final draft = fareDraft;
    if (tariff == null || draft == null) return false;
    return !draft.matches(tariff);
  }

  bool saveFareDraft() {
    if (!can(AdminAction.fareEdit, cityId: fareCityId)) {
      toast('You do not have permission to edit this fare matrix.', ToastKind.error);
      return false;
    }
    final draft = fareDraft;
    if (draft == null) return false;
    final error = draft.validate();
    if (error != null) {
      fareError = error;
      _notify();
      return false;
    }
    final tariff = vehicle(fareCityId, fareVehicleId);
    final target = data?.cities[fareCityId];
    if (tariff == null || target == null) return false;

    final patch = draft.toPatch();
    overrides.putIfAbsent(fareCityId, () => <String, VehiclePatch>{})[fareVehicleId] = patch;
    _saveOverrides();
    _record(
      'fare.update',
      'Updated ${tariff.displayName} in ${target.displayName}: '
          'base ${AdminFormat.peso(patch.baseFare, 2)}, '
          '${AdminFormat.peso(patch.perKmRate, 2)}/km',
      cityId: fareCityId,
    );
    fareDraft = FareDraft.fromTariff(tariff.copyWith(
      baseFare: patch.baseFare,
      baseDistanceKm: patch.baseDistanceKm,
      perKmRate: patch.perKmRate,
      minFare: patch.minFare,
      maxCustomary: patch.maxCustomary,
      typicalCapacity: patch.typicalCapacity,
      active: patch.active,
    ));
    fareError = null;
    fareRevision += 1;
    _notify();
    toast('${tariff.displayName} tariff saved as a local override.');
    return true;
  }

  void resetSelectedFare() {
    final tariff = vehicle(fareCityId, fareVehicleId);
    final hadOverride = overrides[fareCityId]?.remove(fareVehicleId) != null;
    if (hadOverride) {
      if (overrides[fareCityId]!.isEmpty) overrides.remove(fareCityId);
      _saveOverrides();
      _record(
        'fare.reset',
        'Reverted ${tariff?.displayName ?? fareVehicleId} to the bundled dataset',
        cityId: fareCityId,
      );
    }
    fareDraft = _draftForSelection();
    fareError = null;
    fareRevision += 1;
    _notify();
    toast(
      hadOverride
          ? '${tariff?.displayName ?? 'Vehicle'} reverted to the dataset value.'
          : 'Draft discarded.',
      hadOverride ? ToastKind.success : ToastKind.info,
    );
  }

  void clearVehicleOverride(String cityId, String vehicleId) {
    final name = VehicleMeta.name(vehicleId);
    if (overrides[cityId]?.remove(vehicleId) == null) return;
    if (overrides[cityId]!.isEmpty) overrides.remove(cityId);
    _saveOverrides();
    _record('fare.reset', 'Reverted $name to the bundled dataset', cityId: cityId);
    if (fareCityId == cityId && fareVehicleId == vehicleId) {
      fareDraft = _draftForSelection();
      fareRevision += 1;
    }
    _notify();
    toast('$name reverted to the dataset value.');
  }

  void resetAllOverrides() {
    overrides.clear();
    activeCityOverride = null;
    fareDraft = _draftForSelection();
    fareRevision += 1;
    _saveOverrides();
  }

  // ---------------------------------------------------------------------
  // Audit
  // ---------------------------------------------------------------------

  void record(String action, String detail, {String? cityId, String? actorName, String? role}) {
    _record(action, detail, cityId: cityId, actorName: actorName, role: role);
    _notify();
  }

  void _record(
    String action,
    String detail, {
    String? cityId,
    String? actorName,
    String? role,
  }) {
    final entry = AuditEntry(
      id: 'evt_${DateTime.now().millisecondsSinceEpoch}_${audit.length}',
      at: DateTime.now(),
      actorId: user?.id,
      actorName: actorName ?? user?.name ?? 'System',
      role: role ?? user?.role.name ?? 'guest',
      action: action,
      detail: detail,
      cityId: cityId,
    );
    audit = <AuditEntry>[entry, ...audit];
    if (audit.length > 300) audit = audit.sublist(0, 300);
    AdminStorage.writeJson(
      AdminKeys.audit,
      audit.map((item) => item.toJson()).toList(growable: false),
    );
  }

  void clearAudit() {
    audit = <AuditEntry>[];
    AdminStorage.remove(AdminKeys.audit);
    _notify();
  }

  // ---------------------------------------------------------------------
  // Overrides persistence
  // ---------------------------------------------------------------------

  void _restoreOverrides() {
    final json = AdminStorage.readMap(AdminKeys.overrides);
    if (json == null) return;
    activeCityOverride = json['activeCityId'] is String ? json['activeCityId'] as String : null;
    final vehiclesJson = asMap(json['vehicles']);
    for (final cityEntry in vehiclesJson.entries) {
      final patches = asMap(cityEntry.value);
      final clean = <String, VehiclePatch>{};
      for (final patchEntry in patches.entries) {
        final patch = VehiclePatch.fromJson(asMap(patchEntry.value));
        if (patch != null) clean[patchEntry.key] = patch;
      }
      if (clean.isNotEmpty) overrides[cityEntry.key] = clean;
    }
  }

  void _saveOverrides() {
    final vehicles = <String, Map<String, Object?>>{};
    for (final entry in overrides.entries) {
      if (entry.value.isEmpty) continue;
      vehicles[entry.key] = entry.value.map(
        (vehicleId, patch) => MapEntry(vehicleId, patch.toJson()),
      );
    }
    AdminStorage.writeJson(AdminKeys.overrides, <String, Object?>{
      'activeCityId': activeCityOverride,
      'vehicles': vehicles,
    });
  }

  void _restoreAudit() {
    final raw = AdminStorage.readList(AdminKeys.audit);
    if (raw == null) return;
    final restored = <AuditEntry>[];
    for (final item in raw) {
      final entry = AuditEntry.fromJson(asMap(item));
      if (entry != null) restored.add(entry);
    }
    audit = restored.take(300).toList(growable: false);
  }

  // ---------------------------------------------------------------------
  // Toasts & navigation
  // ---------------------------------------------------------------------

  void toast(String message, [ToastKind kind = ToastKind.success]) {
    final entry = AdminToast(message, kind);
    toasts.add(entry);
    _notify();
    Timer(kind == ToastKind.error ? const Duration(seconds: 6) : const Duration(seconds: 4), () {
      toasts.removeWhere((item) => identical(item, entry));
      _notify();
    });
  }

  void dismissToast(AdminToast entry) {
    toasts.remove(entry);
    _notify();
  }

  void navigate(AdminRoute next) {
    var target = next;
    if (target == AdminRoute.audit && !can(AdminAction.auditView)) target = AdminRoute.overview;
    if (target == AdminRoute.settings && !can(AdminAction.settingsView)) target = AdminRoute.overview;
    route = target;
    sidebarOpen = false;
    _notify();
  }

  void setSidebar(bool open) {
    sidebarOpen = open;
    _notify();
  }

  bool isRouteVisible(AdminRoute entry) => switch (entry) {
        AdminRoute.audit => can(AdminAction.auditView),
        AdminRoute.settings => can(AdminAction.settingsView),
        _ => true,
      };

  // ---------------------------------------------------------------------
  // Filters
  // ---------------------------------------------------------------------

  List<CityDataset> filteredCities() {
    final needle = cityQuery.trim().toLowerCase();
    final liveId = activeCityId;
    return sortedCities.where((city) {
      if (needle.isNotEmpty) {
        final haystack =
            '${city.displayName} ${city.province} ${city.region} ${city.id}'.toLowerCase();
        if (!haystack.contains(needle)) return false;
      }
      switch (cityStatus) {
        case CityStatusFilter.all:
          return true;
        case CityStatusFilter.active:
          return city.id == liveId;
        case CityStatusFilter.candidate:
          return city.id != liveId;
        case CityStatusFilter.provisional:
          return city.provenance.provisional;
      }
    }).toList(growable: false);
  }

  List<OrdinanceView> filteredOrdinances() {
    final all = data?.ordinanceViews ?? const <OrdinanceView>[];
    final needle = ordinanceQuery.trim().toLowerCase();
    return all.where((view) {
      if (ordinanceCityId != 'all' && view.cityId != ordinanceCityId) return false;
      if (needle.isEmpty) return true;
      final haystack = <String>[
        view.ordinance.title,
        view.ordinance.summary,
        view.ordinance.ordinanceNumber,
        view.ordinance.vehicleApplicability,
        view.ordinance.discountTerms,
        view.cityName,
      ].join(' ').toLowerCase();
      return haystack.contains(needle);
    }).toList(growable: false);
  }

  List<TripRecord> filteredTrips() {
    final needle = tripQuery.trim().toLowerCase();
    return trips.where((trip) {
      if (tripCityId != 'all' && trip.cityId != tripCityId) return false;
      if (tripVehicleId != 'all' && trip.vehicleId != tripVehicleId) return false;
      if (tripStatus != null && trip.status != tripStatus) return false;
      if (needle.isEmpty) return true;
      final haystack = <String>[
        trip.id,
        trip.cityName,
        trip.vehicleName,
        trip.origin,
        trip.destination,
        trip.status.name,
      ].join(' ').toLowerCase();
      return haystack.contains(needle);
    }).toList(growable: false);
  }

  List<AuditEntry> filteredAudit() {
    final needle = auditQuery.trim().toLowerCase();
    return audit.where((entry) {
      if (auditActor != 'all' && entry.actorName != auditActor) return false;
      if (needle.isEmpty) return true;
      final haystack = <String>[
        entry.actorName,
        entry.detail,
        auditActionLabel(entry.action),
        entry.role,
      ].join(' ').toLowerCase();
      return haystack.contains(needle);
    }).toList(growable: false);
  }

  List<String> get auditActors {
    final names = <String>{};
    for (final entry in audit) {
      names.add(entry.actorName);
    }
    final list = names.toList()..sort();
    return list;
  }

  double get tripAverage {
    if (trips.isEmpty) return 0;
    return trips.fold<double>(0, (sum, trip) => sum + trip.estimate) / trips.length;
  }

  int get flaggedTrips => trips.where((trip) => trip.status != TripStatus.completed).length;
}

// -----------------------------------------------------------------------
// Presentation labels
// -----------------------------------------------------------------------

const Map<String, String> _actionLabels = <String, String>{
  'auth.login': 'Signed in',
  'auth.failed': 'Failed sign-in',
  'auth.locked': 'Lockout triggered',
  'auth.logout': 'Signed out',
  'city.activate': 'Active city changed',
  'fare.update': 'Fare matrix updated',
  'fare.reset': 'Fare reverted',
  'export.trips': 'Trips exported',
  'export.audit': 'Audit exported',
  'settings.reset': 'Workspace reset',
};

String auditActionLabel(String action) {
  final known = _actionLabels[action];
  if (known != null) return known;
  final spaced = action.replaceAll('.', ' ');
  return spaced
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase() + part.substring(1))
      .join(' ');
}

String auditActionKind(String action) {
  if (action == 'auth.failed' || action == 'auth.locked') return 'danger';
  if (action == 'auth.login') return 'ok';
  if (action == 'fare.update' || action == 'city.activate') return 'info';
  if (action.contains('reset')) return 'warn';
  return 'neutral';
}
