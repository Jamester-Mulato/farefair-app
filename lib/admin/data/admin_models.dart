import 'dart:math' as math;

double asDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

int asInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

String asString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  return value.toString();
}

bool asBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is String) return value.toLowerCase() == 'true';
  if (value is num) return value != 0;
  return fallback;
}

Map<String, dynamic> asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, item) => MapEntry('$key', item));
  return const <String, dynamic>{};
}

List<dynamic> asList(Object? value) => value is List ? value : const <dynamic>[];

/// Vehicle display names, matching the Flutter app's vehicle catalog.
class VehicleMeta {
  const VehicleMeta._();

  static const Map<String, String> names = <String, String>{
    'tricycle': 'Tricycle',
    'habal-habal': 'Habal-habal',
    'skylab': 'Skylab',
    'jeepney': 'Jeepney',
    'multicab': 'Multicab',
    'motorela': 'Motorela',
    'trisikad': 'Trisikad',
    'bao-bao': 'Bao-bao',
    'modern-puj': 'Modern PUJ',
  };

  static String name(String id) {
    final known = names[id];
    if (known != null) return known;
    return id
        .replaceAll(RegExp(r'[-_]'), ' ')
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
  }
}

class FarePolicy {
  const FarePolicy({
    this.discountRate = 0.20,
    this.customaryLeewayMin = 0.92,
    this.customaryLeewayMax = 1.12,
    this.minPassengers = 1,
    this.maxPassengers = 6,
    this.pakyawSeatCap = 4,
  });

  final double discountRate;
  final double customaryLeewayMin;
  final double customaryLeewayMax;
  final int minPassengers;
  final int maxPassengers;
  final int pakyawSeatCap;

  factory FarePolicy.fromJson(Map<String, dynamic> json) => FarePolicy(
        discountRate: asDouble(json['discountRate'], 0.20),
        customaryLeewayMin: asDouble(json['customaryLeewayMin'], 0.92),
        customaryLeewayMax: asDouble(json['customaryLeewayMax'], 1.12),
        minPassengers: asInt(json['minPassengers'], 1),
        maxPassengers: asInt(json['maxPassengers'], 6),
        pakyawSeatCap: asInt(json['pakyawSeatCap'], 4),
      );
}

class Provenance {
  const Provenance({
    this.provisional = true,
    this.source = '',
    this.lastVerified,
  });

  final bool provisional;
  final String source;
  final String? lastVerified;

  factory Provenance.fromJson(Map<String, dynamic> json) => Provenance(
        provisional: asBool(json['provisional'], true),
        source: asString(json['source']),
        lastVerified: json['lastVerified'] == null ? null : asString(json['lastVerified']),
      );
}

class DemoRoute {
  const DemoRoute({
    this.originName = 'City Hall',
    this.destinationName = 'Public Market',
    this.distanceKm = 2.4,
  });

  final String originName;
  final String destinationName;
  final double distanceKm;

  factory DemoRoute.fromJson(Map<String, dynamic> json) => DemoRoute(
        originName: asString(json['originName'], 'City Hall'),
        destinationName: asString(json['destinationName'], 'Public Market'),
        distanceKm: asDouble(json['distanceKm'], 2.4),
      );
}

class VehicleTariff {
  const VehicleTariff({
    required this.vehicleId,
    this.active = true,
    this.baseFare = 0,
    this.baseDistanceKm = 0,
    this.perKmRate = 0,
    this.minFare = 0,
    this.maxCustomary = 0,
    this.typicalCapacity = 4,
    this.regulationMatrix = '',
  });

  final String vehicleId;
  final bool active;
  final double baseFare;
  final double baseDistanceKm;
  final double perKmRate;
  final double minFare;
  final double maxCustomary;
  final int typicalCapacity;
  final String regulationMatrix;

  String get displayName => VehicleMeta.name(vehicleId);

  factory VehicleTariff.fromJson(Map<String, dynamic> json) => VehicleTariff(
        vehicleId: asString(json['vehicleId']),
        active: asBool(json['active'], true),
        baseFare: asDouble(json['baseFare']),
        baseDistanceKm: asDouble(json['baseDistanceKm']),
        perKmRate: asDouble(json['perKmRate']),
        minFare: asDouble(json['minFare']),
        maxCustomary: asDouble(json['maxCustomary']),
        typicalCapacity: asInt(json['typicalCapacity'], 4),
        regulationMatrix: asString(json['regulationMatrix']),
      );

  VehicleTariff copyWith({
    bool? active,
    double? baseFare,
    double? baseDistanceKm,
    double? perKmRate,
    double? minFare,
    double? maxCustomary,
    int? typicalCapacity,
  }) =>
      VehicleTariff(
        vehicleId: vehicleId,
        active: active ?? this.active,
        baseFare: baseFare ?? this.baseFare,
        baseDistanceKm: baseDistanceKm ?? this.baseDistanceKm,
        perKmRate: perKmRate ?? this.perKmRate,
        minFare: minFare ?? this.minFare,
        maxCustomary: maxCustomary ?? this.maxCustomary,
        typicalCapacity: typicalCapacity ?? this.typicalCapacity,
        regulationMatrix: regulationMatrix,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'active': active,
        'baseFare': baseFare,
        'baseDistanceKm': baseDistanceKm,
        'perKmRate': perKmRate,
        'minFare': minFare,
        'maxCustomary': maxCustomary,
        'typicalCapacity': typicalCapacity,
      };
}

class Ordinance {
  const Ordinance({
    required this.id,
    required this.title,
    this.municipality = '',
    this.ordinanceNumber = '',
    this.dateEnacted = '',
    this.summary = '',
    this.vehicleApplicability = '',
    this.baseFare = 0,
    this.succeedingKmRate = 0,
    this.discountTerms = '',
  });

  final String id;
  final String title;
  final String municipality;
  final String ordinanceNumber;
  final String dateEnacted;
  final String summary;
  final String vehicleApplicability;
  final double baseFare;
  final double succeedingKmRate;
  final String discountTerms;

  factory Ordinance.fromJson(Map<String, dynamic> json) => Ordinance(
        id: asString(json['id']),
        title: asString(json['title']),
        municipality: asString(json['municipality']),
        ordinanceNumber: asString(json['ordinanceNumber']),
        dateEnacted: asString(json['dateEnacted']),
        summary: asString(json['summary']),
        vehicleApplicability: asString(json['vehicleApplicability']),
        baseFare: asDouble(json['baseFare']),
        succeedingKmRate: asDouble(json['succeedingKmRate']),
        discountTerms: asString(json['discountTerms']),
      );
}

class OrdinanceView {
  const OrdinanceView({
    required this.ordinance,
    required this.cityId,
    required this.cityName,
    required this.provisional,
  });

  final Ordinance ordinance;
  final String cityId;
  final String cityName;
  final bool provisional;
}

class CityDataset {
  const CityDataset({
    required this.id,
    required this.displayName,
    this.province = '',
    this.region = '',
    this.status = 'candidate',
    this.centroLabel = '',
    this.centerLat = 0,
    this.centerLng = 0,
    this.provenance = const Provenance(),
    this.farePolicy = const FarePolicy(),
    this.demoRoute = const DemoRoute(),
    this.vehicles = const <VehicleTariff>[],
    this.ordinances = const <Ordinance>[],
  });

  final String id;
  final String displayName;
  final String province;
  final String region;
  final String status;
  final String centroLabel;
  final double centerLat;
  final double centerLng;
  final Provenance provenance;
  final FarePolicy farePolicy;
  final DemoRoute demoRoute;
  final List<VehicleTariff> vehicles;
  final List<Ordinance> ordinances;

  String get shortName {
    final comma = displayName.indexOf(',');
    return comma == -1 ? displayName : displayName.substring(0, comma);
  }

  int get activeVehicles => vehicles.where((vehicle) => vehicle.active).length;

  factory CityDataset.fromJson(Map<String, dynamic> json) {
    final center = asMap(json['center']);
    return CityDataset(
      id: asString(json['id']),
      displayName: asString(json['displayName']),
      province: asString(json['province']),
      region: asString(json['region']),
      status: asString(json['status'], 'candidate'),
      centroLabel: asString(json['centroLabel']),
      centerLat: asDouble(center['lat']),
      centerLng: asDouble(center['lng']),
      provenance: Provenance.fromJson(asMap(json['provenance'])),
      farePolicy: FarePolicy.fromJson(asMap(json['farePolicy'])),
      demoRoute: DemoRoute.fromJson(asMap(json['demoRoute'])),
      vehicles: asList(json['vehicles'])
          .map((item) => VehicleTariff.fromJson(asMap(item)))
          .toList(growable: false),
      ordinances: asList(json['ordinances'])
          .map((item) => Ordinance.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }

  CityDataset copyWith({List<VehicleTariff>? vehicles}) => CityDataset(
        id: id,
        displayName: displayName,
        province: province,
        region: region,
        status: status,
        centroLabel: centroLabel,
        centerLat: centerLat,
        centerLng: centerLng,
        provenance: provenance,
        farePolicy: farePolicy,
        demoRoute: demoRoute,
        vehicles: vehicles ?? this.vehicles,
        ordinances: ordinances,
      );
}

enum TripStatus {
  completed,
  flagged,
  disputed;

  static TripStatus parse(Object? value) {
    final text = asString(value, 'completed');
    return TripStatus.values.firstWhere(
      (item) => item.name == text,
      orElse: () => TripStatus.completed,
    );
  }
}

enum DiscountType {
  none,
  student,
  senior,
  pwd;

  static DiscountType parse(Object? value) {
    final text = asString(value, 'none');
    return DiscountType.values.firstWhere(
      (item) => item.name == text,
      orElse: () => DiscountType.none,
    );
  }

  String get label => switch (this) {
        DiscountType.none => 'None',
        DiscountType.student => 'Student · 20%',
        DiscountType.senior => 'Senior · 20%',
        DiscountType.pwd => 'PWD · 20%',
      };

  String get csvLabel => switch (this) {
        DiscountType.none => 'None',
        DiscountType.student => 'student',
        DiscountType.senior => 'senior',
        DiscountType.pwd => 'pwd',
      };
}

class TripRecord {
  const TripRecord({
    required this.id,
    required this.timestamp,
    required this.cityId,
    required this.cityName,
    required this.vehicleId,
    required this.vehicleName,
    required this.origin,
    required this.destination,
    required this.distanceKm,
    required this.durationMin,
    required this.passengers,
    required this.pakyaw,
    required this.discountType,
    required this.estimate,
    required this.fareMin,
    required this.fareMax,
    required this.status,
    required this.flagReason,
    required this.recordedVia,
  });

  final String id;
  final DateTime timestamp;
  final String cityId;
  final String cityName;
  final String vehicleId;
  final String vehicleName;
  final String origin;
  final String destination;
  final double distanceKm;
  final int durationMin;
  final int passengers;
  final bool pakyaw;
  final DiscountType discountType;
  final double estimate;
  final double fareMin;
  final double fareMax;
  final TripStatus status;
  final String flagReason;
  final String recordedVia;
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.at,
    required this.actorName,
    required this.role,
    required this.action,
    required this.detail,
    this.actorId,
    this.cityId,
  });

  final String id;
  final DateTime at;
  final String? actorId;
  final String actorName;
  final String role;
  final String action;
  final String detail;
  final String? cityId;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'at': at.toIso8601String(),
        'actorId': actorId,
        'actorName': actorName,
        'role': role,
        'action': action,
        'detail': detail,
        'cityId': cityId,
      };

  static AuditEntry? fromJson(Map<String, dynamic> json) {
    final at = DateTime.tryParse(asString(json['at']));
    final action = asString(json['action']);
    if (at == null || action.isEmpty) return null;
    return AuditEntry(
      id: asString(json['id']),
      at: at,
      actorId: json['actorId'] == null ? null : asString(json['actorId']),
      actorName: asString(json['actorName'], 'System'),
      role: asString(json['role'], 'guest'),
      action: action,
      detail: asString(json['detail']),
      cityId: json['cityId'] == null ? null : asString(json['cityId']),
    );
  }
}

/// Local fare override for one vehicle.
class VehiclePatch {
  const VehiclePatch({
    required this.baseFare,
    required this.baseDistanceKm,
    required this.perKmRate,
    required this.minFare,
    required this.maxCustomary,
    required this.typicalCapacity,
    required this.active,
  });

  final double baseFare;
  final double baseDistanceKm;
  final double perKmRate;
  final double minFare;
  final double maxCustomary;
  final int typicalCapacity;
  final bool active;

  factory VehiclePatch.fromTariff(VehicleTariff tariff) => VehiclePatch(
        baseFare: tariff.baseFare,
        baseDistanceKm: tariff.baseDistanceKm,
        perKmRate: tariff.perKmRate,
        minFare: tariff.minFare,
        maxCustomary: tariff.maxCustomary,
        typicalCapacity: tariff.typicalCapacity,
        active: tariff.active,
      );

  VehicleTariff applyTo(VehicleTariff tariff) => tariff.copyWith(
        baseFare: baseFare,
        baseDistanceKm: baseDistanceKm,
        perKmRate: perKmRate,
        minFare: minFare,
        maxCustomary: maxCustomary,
        typicalCapacity: typicalCapacity,
        active: active,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'baseFare': baseFare,
        'baseDistanceKm': baseDistanceKm,
        'perKmRate': perKmRate,
        'minFare': minFare,
        'maxCustomary': maxCustomary,
        'typicalCapacity': typicalCapacity,
        'active': active,
      };

  static VehiclePatch? fromJson(Map<String, dynamic> json) {
    final baseFare = json['baseFare'];
    if (baseFare is! num) return null;
    return VehiclePatch(
      baseFare: asDouble(baseFare),
      baseDistanceKm: asDouble(json['baseDistanceKm']),
      perKmRate: asDouble(json['perKmRate']),
      minFare: asDouble(json['minFare']),
      maxCustomary: asDouble(json['maxCustomary']),
      typicalCapacity: asInt(json['typicalCapacity'], 4),
      active: asBool(json['active'], true),
    );
  }
}

class SourceInfo {
  const SourceInfo({
    required this.kind,
    this.base = '',
    this.error,
  });

  final String kind; // 'assets'
  final String base;
  final String? error;

  bool get isLive => kind == 'assets';

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind,
        'base': base,
        'error': error,
      };
}

class AdminData {
  const AdminData({
    required this.cities,
    required this.activeCityId,
    required this.source,
  });

  final Map<String, CityDataset> cities;
  final String activeCityId;
  final SourceInfo source;

  List<CityDataset> get sortedCities {
    final list = cities.values.toList(growable: false);
    list.sort((a, b) {
      final aLive = a.id == activeCityId ? 0 : 1;
      final bLive = b.id == activeCityId ? 0 : 1;
      return aLive.compareTo(bLive) != 0
          ? aLive.compareTo(bLive)
          : a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return list;
  }

  List<OrdinanceView> get ordinanceViews {
    final views = <OrdinanceView>[];
    for (final city in cities.values) {
      for (final ordinance in city.ordinances) {
        views.add(OrdinanceView(
          ordinance: ordinance,
          cityId: city.id,
          cityName: city.displayName,
          provisional: city.provenance.provisional,
        ));
      }
    }
    views.sort((a, b) {
      final byCity = a.cityName.toLowerCase().compareTo(b.cityName.toLowerCase());
      return byCity != 0
          ? byCity
          : a.ordinance.title.toLowerCase().compareTo(b.ordinance.title.toLowerCase());
    });
    return views;
  }

  List<String> get vehicleIds {
    final ids = <String>[];
    for (final city in cities.values) {
      for (final vehicle in city.vehicles) {
        if (!ids.contains(vehicle.vehicleId)) ids.add(vehicle.vehicleId);
      }
    }
    return ids;
  }
}

/// Adds two doubles the naive way but returns a stable, rounded currency value.
double roundMoney(double value) => (value * 100).roundToDouble() / 100;

double clampDouble(double value, double min, double max) => math.min(math.max(value, min), max);
