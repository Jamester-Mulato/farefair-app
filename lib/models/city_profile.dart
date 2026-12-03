import 'fare_ordinance.dart';
import 'vehicle_type.dart';

/// Provenance metadata carried by every city dataset. LGU-validated data
/// ships with `provisional: false` plus a verification date; placeholder
/// data stays `provisional: true` until the official LGU fare ordinance
/// replaces it.
class DataProvenance {
  final bool provisional;
  final String source;
  final String? lastVerified;

  const DataProvenance({
    required this.provisional,
    required this.source,
    this.lastVerified,
  });

  factory DataProvenance.fromJson(Map<String, Object?> json) => DataProvenance(
        provisional: (json['provisional'] as bool?) ?? true,
        source: (json['source'] as String?) ?? 'unspecified',
        lastVerified: json['lastVerified'] as String?,
      );
}

double _asDouble(Object? value, double fallback) {
  return value is num ? value.toDouble() : fallback;
}

/// City-level fare computation policy — the numbers that used to be
/// hardcoded inside TripState, now data-driven and LGU-adjustable per city.
class FarePolicy {
  /// Statutory discount fraction for students / seniors / PWDs (0.20 = 20%).
  final double discountRate;

  /// Customary negotiation leeway bounds around the computed fare.
  final double customaryLeewayMin;
  final double customaryLeewayMax;

  /// Inclusive passenger-count bounds for the estimator controls.
  final int minPassengers;
  final int maxPassengers;

  /// Pakyaw (whole-vehicle hire) pays for at most this many seats.
  final int pakyawSeatCap;

  const FarePolicy({
    this.discountRate = 0.20,
    this.customaryLeewayMin = 0.92,
    this.customaryLeewayMax = 1.12,
    this.minPassengers = 1,
    this.maxPassengers = 6,
    this.pakyawSeatCap = 4,
  });

  factory FarePolicy.fromJson(Map<String, Object?> json) => FarePolicy(
        discountRate: _asDouble(json['discountRate'], 0.20),
        customaryLeewayMin: _asDouble(json['customaryLeewayMin'], 0.92),
        customaryLeewayMax: _asDouble(json['customaryLeewayMax'], 1.12),
        minPassengers: (json['minPassengers'] as num?)?.toInt() ?? 1,
        maxPassengers: (json['maxPassengers'] as num?)?.toInt() ?? 6,
        pakyawSeatCap: (json['pakyawSeatCap'] as num?)?.toInt() ?? 4,
      );
}

/// The fixed showcase route rendered on the Fare Map home screen. Purely
/// display data — swapped per city via its dataset file.
class DemoRoute {
  final String originName;
  final String destinationName;
  final double distanceKm;

  const DemoRoute({
    required this.originName,
    required this.destinationName,
    required this.distanceKm,
  });

  factory DemoRoute.fromJson(Map<String, Object?> json) => DemoRoute(
        originName: (json['originName'] as String?) ?? 'City Proper',
        destinationName:
            (json['destinationName'] as String?) ?? 'Central Terminal',
        distanceKm: _asDouble(json['distanceKm'], 3.8),
      );
}

/// City-specific fare profile for one vehicle type. Fields omitted by a
/// dataset fall back to the compiled-in [VehicleInfo] defaults, so an LGU
/// file may ship partial overrides (e.g. only a new base fare).
class VehicleFareProfile {
  final String vehicleId;
  final double baseFare;
  final double baseDistanceKm;
  final double perKmRate;
  final double minFare;
  final double maxCustomary;
  final int typicalCapacity;
  final String regulationMatrix;
  final bool active;

  const VehicleFareProfile({
    required this.vehicleId,
    required this.baseFare,
    required this.baseDistanceKm,
    required this.perKmRate,
    required this.minFare,
    required this.maxCustomary,
    required this.typicalCapacity,
    required this.regulationMatrix,
    this.active = true,
  });

  factory VehicleFareProfile.fromJson(Map<String, Object?> json) {
    final String id = (json['vehicleId'] as String?) ?? '';
    final VehicleInfo fallback = VehicleInfo.getById(id);
    return VehicleFareProfile(
      vehicleId: id,
      baseFare: _asDouble(json['baseFare'], fallback.baseFare),
      baseDistanceKm:
          _asDouble(json['baseDistanceKm'], fallback.baseDistanceKm),
      perKmRate: _asDouble(json['perKmRate'], fallback.perKmRate),
      minFare: _asDouble(json['minFare'], fallback.minFare),
      maxCustomary: _asDouble(json['maxCustomary'], fallback.maxCustomary),
      typicalCapacity: (json['typicalCapacity'] as num?)?.toInt() ??
          fallback.typicalCapacity,
      regulationMatrix:
          (json['regulationMatrix'] as String?) ?? fallback.regulationMatrix,
      active: (json['active'] as bool?) ?? true,
    );
  }

  /// Applies this city profile onto the UI-facing [VehicleInfo] defaults,
  /// producing the vehicle as it should be presented inside this city.
  VehicleInfo applyTo(VehicleInfo base) => VehicleInfo(
        category: base.category,
        id: vehicleId.isEmpty ? base.id : vehicleId,
        name: base.name,
        tag: base.tag,
        description: base.description,
        icon: base.icon,
        baseFare: baseFare,
        baseDistanceKm: baseDistanceKm,
        perKmRate: perKmRate,
        minFare: minFare,
        maxCustomary: maxCustomary,
        typicalCapacity: typicalCapacity,
        regulationMatrix: regulationMatrix,
      );
}

/// Lightweight identity of a deployable city. The bundled list below keeps
/// the city selector fully populated even before (or without) the
/// asset-backed dataset files loading.
class CityIdentity {
  final String id;
  final String displayName;
  final String province;
  final String region;
  final double centerLat;
  final double centerLng;
  final String centroLabel;

  const CityIdentity({
    required this.id,
    required this.displayName,
    required this.province,
    required this.region,
    required this.centerLat,
    required this.centerLng,
    required this.centroLabel,
  });
}

/// Compiled-in identity catalog. The app is a single-city, single-vehicle
/// tricycle reference: Cabadbaran is the only LGU it can focus on.
const List<CityIdentity> bundledCityIdentities = [
  CityIdentity(
    id: 'cabadbaran',
    displayName: 'Cabadbaran City, Caraga',
    province: 'Agusan del Norte',
    region: 'Caraga (Region XIII)',
    centerLat: 9.1157,
    centerLng: 125.5427,
    centroLabel: 'Cabadbaran Centro',
  ),
];

/// A complete deployable city dataset: identity, geography, fare policy,
/// per-vehicle fare matrix, ordinances and provenance. Every city the app
/// can focus on — the active Cabadbaran dataset and all candidate cities —
/// ships as one JSON file under assets/data/cities/.
class CityProfile {
  final String id;
  final String displayName;
  final String province;
  final String region;

  /// 'active' (deployed focus city) or 'candidate' (selectable, data
  /// still provisional / pending LGU validation).
  final String status;

  /// Short suffix rendered in the map HUD's GPS status pill.
  final String centroLabel;

  /// Geographic center (city proper) anchoring map projections, the GPS
  /// simulator corridor and stylized history routes.
  final double centerLat;
  final double centerLng;

  final DataProvenance provenance;
  final FarePolicy farePolicy;
  final DemoRoute demoRoute;
  final List<VehicleFareProfile> vehicles;
  final List<FareOrdinance> ordinances;

  /// Deterministic simulator corridor for the test-harness GPS pipeline
  /// (waypoint pairs walking the city's arterials). Null keeps the
  /// compiled-in default corridor.
  final List<(double, double)>? simulatorCorridor;

  const CityProfile({
    required this.id,
    required this.displayName,
    required this.province,
    required this.region,
    required this.status,
    required this.centroLabel,
    required this.centerLat,
    required this.centerLng,
    required this.provenance,
    required this.farePolicy,
    required this.demoRoute,
    required this.vehicles,
    required this.ordinances,
    this.simulatorCorridor,
  });

  factory CityProfile.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> center =
        (json['center'] as Map?)?.cast<String, Object?>() ?? const {};
    final Map<String, Object?> provenanceJson =
        (json['provenance'] as Map?)?.cast<String, Object?>() ?? const {};
    final Map<String, Object?> farePolicyJson =
        (json['farePolicy'] as Map?)?.cast<String, Object?>() ?? const {};
    final Map<String, Object?> demoRouteJson =
        (json['demoRoute'] as Map?)?.cast<String, Object?>() ?? const {};
    final List<dynamic> vehiclesJson =
        json['vehicles'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic> ordinancesJson =
        json['ordinances'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic>? corridorJson =
        json['simulatorCorridor'] as List<dynamic>?;

    return CityProfile(
      id: (json['id'] as String?) ?? '',
      displayName:
          (json['displayName'] as String?) ?? 'Cabadbaran City, Caraga',
      province: (json['province'] as String?) ?? '',
      region: (json['region'] as String?) ?? 'Mindanao',
      status: (json['status'] as String?) ?? 'candidate',
      centroLabel: (json['centroLabel'] as String?) ?? 'City Centro',
      centerLat: _asDouble(center['lat'], 9.1157),
      centerLng: _asDouble(center['lng'], 125.5427),
      provenance: DataProvenance.fromJson(provenanceJson),
      farePolicy: FarePolicy.fromJson(farePolicyJson),
      demoRoute: DemoRoute.fromJson(demoRouteJson),
      vehicles: <VehicleFareProfile>[
        for (final dynamic v in vehiclesJson)
          VehicleFareProfile.fromJson((v as Map).cast<String, Object?>()),
      ],
      ordinances: <FareOrdinance>[
        for (final dynamic o in ordinancesJson)
          FareOrdinance.fromMap((o as Map).cast<String, Object?>()),
      ],
      simulatorCorridor: corridorJson == null
          ? null
          : <(double, double)>[
              for (final dynamic pair in corridorJson)
                (
                  _asDouble((pair as List<dynamic>)[0], 0.0),
                  _asDouble(pair[1], 0.0),
                ),
            ],
    );
  }

  /// Fare matrix entry for [vehicleId], or null when the city dataset does
  /// not override that vehicle (callers fall back to compiled defaults).
  VehicleFareProfile? fareFor(String vehicleId) {
    for (final VehicleFareProfile profile in vehicles) {
      if (profile.vehicleId == vehicleId) return profile;
    }
    return null;
  }

  bool get isProvisional => provenance.provisional;

  /// Compiled-in default dataset for the active focus city — Cabadbaran.
  /// Mirrors assets/data/cities/cabadbaran.json exactly so the app is
  /// fully functional before the asset bundle loads (and stays functional
  /// if it ever fails to load). Tricycle fares come from Special City
  /// Ordinance No. 2020-012 as posted on 2026-07-17; road-vehicle fares come
  /// from the LTFRB national guides effective 2026-09-28.
  static CityProfile get cabadbaranDefault => CityProfile(
        id: 'cabadbaran',
        displayName: 'Cabadbaran City, Caraga',
        province: 'Agusan del Norte',
        region: 'Caraga (Region XIII)',
        status: 'active',
        centroLabel: 'Cabadbaran Centro',
        centerLat: 9.1157,
        centerLng: 125.5427,
        provenance: const DataProvenance(
          provisional: false,
          source:
              'Cabadbaran City Security and Traffic Management Task Force posting, '
              '17 July 2026, headed SPECIAL CITY ORDINANCE NO. 2020-012',
        ),
        farePolicy: const FarePolicy(
          customaryLeewayMin: 1.0,
          customaryLeewayMax: 1.0,
          maxPassengers: 4,
        ),
        demoRoute: const DemoRoute(
          originName: 'Cabadbaran City Hall',
          destinationName: 'Cabadbaran Public Market',
          distanceKm: 2.4,
        ),
        vehicles: <VehicleFareProfile>[
          for (final VehicleInfo v in VehicleInfo.allVehicles)
            _cabadbaranVehicle(v),
        ],
        ordinances: _cabadbaranDefaultOrdinances,
        simulatorCorridor: const <(double, double)>[
          (9.116240, 125.541843), // Cabadbaran City Hall / Plaza
          (9.116355, 125.541890),
          (9.116469, 125.541936),
          (9.116584, 125.541983),
          (9.116698, 125.542029),
          (9.116813, 125.542076),
          (9.116861, 125.542177),
          (9.116908, 125.542279),
          (9.116956, 125.542380),
          (9.117003, 125.542482),
          (9.117051, 125.542583),
          (9.117007, 125.542690),
          (9.116963, 125.542796),
          (9.116918, 125.542903),
          (9.116874, 125.543009),
          (9.116830, 125.543116),
          (9.116786, 125.543222),
          (9.116742, 125.543329),
          (9.116698, 125.543435),
          (9.116653, 125.543542),
          (9.116609, 125.543648),
          (9.116565, 125.543755),
          (9.116521, 125.543861),
          (9.116477, 125.543968),
          (9.116433, 125.544074),
          (9.116388, 125.544181),
          (9.116344, 125.544287),
          (9.116300, 125.544394),
          (9.116258, 125.544496),
          (9.116215, 125.544598),
          (9.116173, 125.544701),
          (9.116131, 125.544803),
          (9.116088, 125.544905),
          (9.116046, 125.545007),
          (9.116000, 125.545119),
          (9.115953, 125.545230),
          (9.115907, 125.545342),
          (9.115875, 125.545421),
          (9.115829, 125.545532),
          (9.115789, 125.545625),
          (9.115744, 125.545728),
          (9.115700, 125.545832),
          (9.115654, 125.545939),
          (9.115608, 125.546045),
          (9.115562, 125.546152),
          (9.115516, 125.546259),
          (9.115470, 125.546366),
          (9.115424, 125.546473),
          (9.115378, 125.546580),
          (9.115333, 125.546687),
          (9.115287, 125.546794),
          (9.115241, 125.546901),
          (9.115195, 125.547008),
          (9.115149, 125.547115),
          (9.115103, 125.547222),
          (9.115057, 125.547329),
          (9.115013, 125.547436),
          (9.114968, 125.547543),
          (9.114923, 125.547650),
          (9.114879, 125.547757),
          (9.114835, 125.547864),
          (9.114790, 125.547971),
          (9.114745, 125.548078),
          (9.114701, 125.548185),
          (9.114653, 125.548302),
          (9.114605, 125.548419),
          (9.114557, 125.548537),
          (9.114509, 125.548654),
          (9.114461, 125.548771),
          (9.114413, 125.548888),
          (9.114367, 125.549001),
          (9.114320, 125.549115),
          (9.114274, 125.549228),
          (9.114231, 125.549334),
          (9.114187, 125.549440),
          (9.114144, 125.549546),
          (9.114101, 125.549652),
          (9.114057, 125.549758),
          (9.114014, 125.549864),
          (9.113971, 125.549970),
          (9.113927, 125.550075),
          (9.113884, 125.550181),
          (9.113841, 125.550287),
          (9.113797, 125.550393),
          (9.113754, 125.550499),
          (9.113711, 125.550605),
          (9.113667, 125.550711),
          (9.113624, 125.550817),
          (9.113575, 125.550931),
          (9.113527, 125.551046),
          (9.113478, 125.551160),
          (9.113429, 125.551275),
          (9.113381, 125.551389),
          (9.113332, 125.551504),
          (9.113285, 125.551614),
          (9.113238, 125.551725),
          (9.113191, 125.551835),
          (9.113144, 125.551945),
          (9.113100, 125.552049),
          (9.113055, 125.552154),
          (9.113010, 125.552258),
          (9.112966, 125.552362),
          (9.112922, 125.552466),
          (9.112877, 125.552571),
          (9.112832, 125.552675),
          (9.112788, 125.552779),
          (9.112717, 125.552944),
          (9.112674, 125.553046),
          (9.112631, 125.553147),
          (9.112588, 125.553249),
          (9.112545, 125.553351),
          (9.112502, 125.553452),
          (9.112460, 125.553554),
          (9.112417, 125.553656),
          (9.112374, 125.553758),
          (9.112331, 125.553859),
          (9.112288, 125.553961),
          (9.112242, 125.554070),
          (9.112196, 125.554179),
          (9.112150, 125.554288),
          (9.112105, 125.554398),
          (9.112059, 125.554507),
          (9.112013, 125.554616),
          (9.111967, 125.554725),
          (9.111919, 125.554839),
          (9.111871, 125.554954),
          (9.111822, 125.555068),
          (9.111774, 125.555182),
          (9.111721, 125.555306),
          (9.111669, 125.555430),
          (9.111607, 125.555577),
          (9.111553, 125.555706),
          (9.111498, 125.555834),
          (9.111444, 125.555963),
          (9.111424, 125.556011),
          (9.111375, 125.556128),
          (9.111325, 125.556245),
          (9.111275, 125.556363),
          (9.111226, 125.556480),
          (9.111179, 125.556591),
          (9.111129, 125.556710),
          (9.111078, 125.556829),
          (9.111028, 125.556948),
          (9.110981, 125.557060),
          (9.110933, 125.557172),
          (9.110886, 125.557284),
          (9.110839, 125.557396),
          (9.110791, 125.557508),
          (9.110744, 125.557620),
          (9.110698, 125.557723),
          (9.110652, 125.557826),
          (9.110607, 125.557929),
          (9.110561, 125.558032),
          (9.110515, 125.558135),
          (9.110469, 125.558238),
          (9.110424, 125.558341),
          (9.110378, 125.558444),
          (9.110332, 125.558547),
          (9.110286, 125.558650),
          (9.110240, 125.558753),
          (9.110195, 125.558856),
          (9.110149, 125.558959),
          (9.110103, 125.559062),
          (9.110057, 125.559165),
          (9.110012, 125.559268),
          (9.109966, 125.559371),
          (9.109920, 125.559474),
          (9.109871, 125.559573),
          (9.109822, 125.559672),
          (9.109773, 125.559770),
          (9.109724, 125.559869),
          (9.109666, 125.559944),
          (9.109589, 125.560044),
          (9.109465, 125.560176),
          (9.109327, 125.560279),
          (9.109231, 125.560332),
          (9.109136, 125.560386),
          (9.109031, 125.560444),
          (9.108919, 125.560498),
          (9.108808, 125.560552),
          (9.108777, 125.560567),
          (9.108674, 125.560615),
          (9.108571, 125.560663),
          (9.108469, 125.560712),
          (9.108366, 125.560760),
          (9.108263, 125.560808),
          (9.108160, 125.560856),
          (9.108058, 125.560905),
          (9.107955, 125.560953),
          (9.107852, 125.561001),
          (9.107753, 125.561047),
          (9.107655, 125.561094),
          (9.107556, 125.561140),
          (9.107458, 125.561186),
          (9.107359, 125.561232),
          (9.107260, 125.561279),
          (9.107162, 125.561325),
          (9.107063, 125.561371),
          (9.106965, 125.561417),
          (9.106866, 125.561464),
          (9.106767, 125.561510),
          (9.106669, 125.561556),
          (9.106570, 125.561602),
          (9.106472, 125.561649),
          (9.106373, 125.561695),
          (9.106318, 125.561549),
          (9.106247, 125.561372),
          (9.106174, 125.561237),
          (9.106090, 125.561108),
          (9.106006, 125.560979),
          (9.105951, 125.560899),
          (9.105913, 125.560825),
          (9.105883, 125.560736),
          (9.105850, 125.560649),
          (9.105776, 125.560515),
          (9.105701, 125.560381),
          (9.105623, 125.560187),
          (9.105563, 125.560075),
          (9.105502, 125.559963),
          (9.105442, 125.559851),
          (9.105358, 125.559680),
          (9.105288, 125.559544),
          (9.105246, 125.559440),
          (9.105205, 125.559336),
          (9.105159, 125.559204),
          (9.105113, 125.559071),
          (9.105067, 125.558939),
          (9.105035, 125.558820),
          (9.105003, 125.558701),
          (9.104972, 125.558582),
          (9.104940, 125.558463),
          (9.104908, 125.558348),
          (9.104876, 125.558234),
          (9.104845, 125.558116),
          (9.104815, 125.557999),
          (9.104748, 125.557858),
          (9.104675, 125.557736),
          (9.104602, 125.557613),
          (9.104535, 125.557444),
          (9.104470, 125.557278),
          (9.104449, 125.557223), // Public Market
        ],
      );

  /// Builds the Cabadbaran tricycle profile from the city ordinance, falling
  /// back to the compiled [VehicleInfo] figure.
  static VehicleFareProfile _cabadbaranVehicle(VehicleInfo v) {
    final (double, double, double, double, double, String)? override =
        _cabadbaranVehicleOverrides[v.id];
    return VehicleFareProfile(
      vehicleId: v.id,
      baseFare: override?.$1 ?? v.baseFare,
      baseDistanceKm: override?.$2 ?? v.baseDistanceKm,
      perKmRate: override?.$3 ?? v.perKmRate,
      minFare: override?.$4 ?? v.minFare,
      maxCustomary: override?.$5 ?? v.maxCustomary,
      typicalCapacity: v.typicalCapacity,
      regulationMatrix: override?.$6 ?? v.regulationMatrix,
      active: true,
    );
  }

  /// Per-vehicle Cabadbaran overrides. The app prices the tricycle only, so
  /// this table carries the one ordinance figure: (base fare, base km, per km,
  /// minimum, maximum customary, regulation).
  static const Map<String, (double, double, double, double, double, String)>
      _cabadbaranVehicleOverrides = {
    'tricycle': (
      9.0,
      1.0,
      0.0,
      9.0,
      70.0,
      'Special City Ordinance No. 2020-012, as posted by the CSTMTF on 17 July 2026',
    ),
  };

  /// Ordinances for the compiled-in Cabadbaran default (mirrored by the city's
  /// asset file).
  static const List<FareOrdinance> _cabadbaranDefaultOrdinances = [
    FareOrdinance(
      id: 'cabadbaran-sco-2020-012',
      title: 'Special City Ordinance No. 2020-012',
      municipality: 'Cabadbaran City, Agusan del Norte',
      ordinanceNumber: 'Special City Ordinance No. 2020-012',
      dateEnacted: '2020-07-22',
      summary:
          'Tricycle-for-hire fare schedule for Cabadbaran City: P9.00 within Poblacion and from the Land Transport Terminal, plus a closed per-route table from P9.00 to P70.00. The city\'s 17 July 2026 posting reproduces the table row for row. Declared valid by Sangguniang Panlalawigan Resolution 2020-res-402.',
      vehicleApplicability: 'Tricycle',
      baseFare: 9.0,
      succeedingKmRate: 0.0,
      discountTerms:
          'No discount column is printed. The statutory 20% student, senior and PWD discount is applied from RA 9442, RA 9994, RA 10754 and RA 11314: P7.20 on the P9.00 minimum.',
    ),
  ];
}


