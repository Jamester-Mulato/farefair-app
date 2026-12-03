/// Mobile fare reference for Agusan del Norte.
///
/// Generated from the canonical research files by
/// `ml/scripts/25_sync_mobile_fare_reference.py` into
/// `assets/data/agusan_del_norte_fares.json`. Every amount here is a published
/// row or a published national guide: the app never derives a fare from this
/// file, it only displays and looks up what an LGU or the LTFRB already
/// printed.
///
/// The pack is province-wide even though Cabadbaran is the active focus city:
/// it carries the 12-LGU inventory, Cabadbaran's 66-row tariff, Butuan's
/// fuel-indexed bands, the 11 intercity corridors and all 249 barangays.
library;

import 'fare_ordinance.dart';

double _double(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

String _string(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

Map<String, Object?> _map(Object? value) =>
    (value as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};

List<Map<String, Object?>> _maps(Object? value) => <Map<String, Object?>>[
  for (final dynamic entry in (value as List<dynamic>? ?? const []))
    (entry as Map).cast<String, Object?>(),
];

class FareRoute {
  const FareRoute({
    required this.row,
    required this.from,
    required this.to,
    required this.regular,
    required this.discounted,
    this.via = '',
    this.remark = '',
    this.basis = '',
    this.bidirectional = true,
  });

  final int row;
  final String from;
  final String to;
  final double regular;
  final double discounted;
  final String via;
  final String remark;
  final String basis;
  final bool bidirectional;

  factory FareRoute.fromJson(Map<String, Object?> json) => FareRoute(
    row: (json['row'] as num?)?.toInt() ?? 0,
    from: _string(json['from']),
    to: _string(json['to']),
    regular: _double(json['regular']),
    discounted: _double(json['discounted']),
    via: _string(json['via']),
    remark: _string(json['remark']),
    basis: _string(json['basis']),
    bidirectional: json['bidirectional'] as bool? ?? true,
  );

  /// Case-insensitive match over both endpoints, the via points and the
  /// printed remark, so "luna" finds "Poblacion or Terminal → Antonio Luna".
  bool matches(String query) {
    final String needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    for (final String field in <String>[from, to, via, remark, basis]) {
      if (field.toLowerCase().contains(needle)) return true;
    }
    return false;
  }

  String get label => via.isEmpty ? to : '$to via $via';
}

/// One legal instrument behind the active tariff.
///
/// [status] is the point of the model:
///   valid      — in force (SCO 2020-012)
///   posted     — the tariff the city actually published (17 July 2026)
///   suspended  — set aside but not repealed (City Ordinance No. 2009-17)
///   void       — declared invalid (City Ordinance No. 2026-011)
///   notPosted  — issued but never published, so never a tariff (board matrix)
class FareInstrument {
  const FareInstrument({
    required this.id,
    required this.type,
    required this.number,
    required this.title,
    required this.status,
    required this.statusDate,
    required this.statusNote,
    required this.summary,
    required this.vehicleApplicability,
    this.date = '',
    this.baseFare,
    this.succeedingKmRate,
    this.discountTerms = '',
  });

  final String id;
  final String type;
  final String number;
  final String title;
  final String status;
  final String statusDate;
  final String statusNote;
  final String summary;
  final String vehicleApplicability;
  final String date;
  final double? baseFare;
  final double? succeedingKmRate;
  final String discountTerms;

  bool get hasAmounts => baseFare != null || succeedingKmRate != null;

  String get statusLabel => switch (status) {
    'valid' => 'In force',
    'posted' => 'Posted',
    'suspended' => 'Suspended',
    'void' => 'Void',
    'not_posted' => 'Never posted',
    _ => 'Reference',
  };

  factory FareInstrument.fromJson(Map<String, Object?> json) => FareInstrument(
    id: _string(json['id']),
    type: _string(json['type']),
    number: _string(json['number']),
    title: _string(json['title']),
    status: _string(json['status'], 'reference'),
    statusDate: _string(json['statusDate']),
    statusNote: _string(json['statusNote']),
    summary: _string(json['summary']),
    vehicleApplicability: _string(json['vehicleApplicability']),
    date: _string(json['date']),
    baseFare: (json['baseFare'] as num?)?.toDouble(),
    succeedingKmRate: (json['succeedingKmRate'] as num?)?.toDouble(),
    discountTerms: _string(json['discountTerms']),
  );

  /// Fallback for cities that have no generated reference file yet: the
  /// bundled ordinance list still renders, without a status chain.
  factory FareInstrument.fromOrdinance(FareOrdinance ordinance) =>
      FareInstrument(
        id: ordinance.id,
        type: 'ordinance',
        number: ordinance.ordinanceNumber,
        title: ordinance.title,
        status: 'reference',
        statusDate: ordinance.dateEnacted,
        statusNote: '',
        summary: ordinance.summary,
        vehicleApplicability: ordinance.vehicleApplicability,
        date: ordinance.dateEnacted,
        baseFare: ordinance.baseFare,
        succeedingKmRate: ordinance.succeedingKmRate,
        discountTerms: ordinance.discountTerms,
      );
}

class NationalGuide {
  const NationalGuide({
    required this.id,
    required this.label,
    required this.title,
    required this.rateLabel,
    required this.computation,
  });

  final String id;
  final String label;
  final String title;
  final String rateLabel;
  final String computation;

  factory NationalGuide.fromJson(Map<String, Object?> json) => NationalGuide(
    id: _string(json['id']),
    label: _string(json['label']),
    title: _string(json['title']),
    rateLabel: _string(json['rateLabel']),
    computation: _string(json['computation']),
  );
}

class ExcludedGuide {
  const ExcludedGuide({
    required this.id,
    required this.label,
    required this.reason,
  });

  final String id;
  final String label;
  final String reason;

  factory ExcludedGuide.fromJson(Map<String, Object?> json) => ExcludedGuide(
    id: _string(json['id']),
    label: _string(json['label']),
    reason: _string(json['reason']),
  );
}

class ProvinceScope {
  const ProvinceScope({
    required this.label,
    required this.note,
    required this.lgusTotal,
    required this.lgusWithInstrument,
    required this.lgusWithNumericSchedule,
    required this.lgusMatchingOrdinance,
  });

  final String label;
  final String note;
  final int lgusTotal;
  final int lgusWithInstrument;
  final int lgusWithNumericSchedule;
  final int lgusMatchingOrdinance;

  factory ProvinceScope.fromJson(Map<String, Object?> json) => ProvinceScope(
    label: _string(json['label']),
    note: _string(json['note']),
    lgusTotal: (json['lgusTotal'] as num?)?.toInt() ?? 0,
    lgusWithInstrument: (json['lgusWithInstrument'] as num?)?.toInt() ?? 0,
    lgusWithNumericSchedule:
        (json['lgusWithNumericSchedule'] as num?)?.toInt() ?? 0,
    lgusMatchingOrdinance:
        (json['lgusMatchingOrdinance'] as num?)?.toInt() ?? 0,
  );
}

class FareMatrixSummary {
  const FareMatrixSummary({
    required this.effectiveFrom,
    required this.source,
    required this.notes,
    required this.minimumRegularFare,
    required this.minimumDiscountedFare,
    required this.discountRate,
    required this.provisional,
    this.perKmBeyondPoblacion,
  });

  final String effectiveFrom;
  final String source;
  final String notes;
  final double minimumRegularFare;
  final double minimumDiscountedFare;
  final double discountRate;
  final bool provisional;

  /// Printed add-on for each kilometre (or fraction) beyond Poblacion, when
  /// the schedule carries one. Null for closed per-route tables.
  final double? perKmBeyondPoblacion;

  factory FareMatrixSummary.fromJson(Map<String, Object?> json) =>
      FareMatrixSummary(
        effectiveFrom: _string(json['effectiveFrom']),
        source: _string(json['source']),
        notes: _string(json['notes']),
        minimumRegularFare: _double(json['minimumRegularFare']),
        minimumDiscountedFare: _double(json['minimumDiscountedFare']),
        discountRate: _double(json['discountRate'], 0.2),
        provisional: json['provisional'] as bool? ?? true,
        perKmBeyondPoblacion: json['perKmBeyondPoblacion'] == null
            ? null
            : _double(json['perKmBeyondPoblacion']),
      );
}

/// One barangay in the province pack. [lguName] travels with the name so
/// "Poblacion" in Carmen and "Poblacion" in Tubay stay distinguishable.
class FarePlace {
  const FarePlace({
    required this.name,
    required this.lguId,
    required this.lguName,
    this.isPoblacion = false,
  });

  final String name;
  final String lguId;
  final String lguName;
  final bool isPoblacion;

  factory FarePlace.fromJson(Map<String, Object?> json) => FarePlace(
    name: _string(json['name']),
    lguId: _string(json['lguId']),
    lguName: _string(json['lguName']),
    isPoblacion: json['isPoblacion'] as bool? ?? false,
  );

  bool matches(String query) {
    final String needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return name.toLowerCase().contains(needle) ||
        lguName.toLowerCase().contains(needle);
  }
}

/// One pump-price band in Butuan's fuel-indexed base fare. The ordinance gives
/// a base for the first four kilometres only; it publishes no succeeding rate.
class FuelBand {
  const FuelBand({
    required this.fuelMin,
    required this.fuelMax,
    required this.baseFare,
  });

  final double fuelMin;
  final double fuelMax;
  final double baseFare;

  factory FuelBand.fromJson(Map<String, Object?> json) => FuelBand(
    fuelMin: _double(json['fuelMin']),
    fuelMax: _double(json['fuelMax']),
    baseFare: _double(json['baseFare']),
  );

  String get fuelRange =>
      '₱${fuelMin.toStringAsFixed(0)}–₱${fuelMax.toStringAsFixed(0)}/L';
}

class LguRegulatedVehicle {
  const LguRegulatedVehicle({required this.id, required this.label});

  final String id;
  final String label;

  factory LguRegulatedVehicle.fromJson(Map<String, Object?> json) =>
      LguRegulatedVehicle(
        id: _string(json['id']),
        label: _string(json['label']),
      );
}

class LguInstrument {
  const LguInstrument({
    required this.type,
    required this.number,
    required this.title,
    this.date = '',
    this.reviewResolution = '',
    this.documentUrl = '',
    this.approvedBy = '',
    this.coverage = '',
  });

  final String type;
  final String number;
  final String title;
  final String date;
  final String reviewResolution;
  final String documentUrl;
  final String approvedBy;
  final String coverage;

  factory LguInstrument.fromJson(Map<String, Object?> json) => LguInstrument(
    type: _string(json['type']),
    number: _string(json['number'], 'Not identified'),
    title: _string(json['title']),
    date: _string(json['date']),
    reviewResolution: _string(json['reviewResolution']),
    documentUrl: _string(json['documentUrl']),
    approvedBy: _string(json['approvedBy']),
    coverage: _string(json['coverage']),
  );
}

class RelatedInstrument {
  const RelatedInstrument({
    required this.number,
    required this.title,
    required this.relevance,
  });

  final String number;
  final String title;
  final String relevance;

  factory RelatedInstrument.fromJson(Map<String, Object?> json) =>
      RelatedInstrument(
        number: _string(json['number']),
        title: _string(json['title']),
        relevance: _string(json['relevance']),
      );
}

/// One of the 12 city/municipal entries in the province inventory.
class LguFareProfile {
  const LguFareProfile({
    required this.id,
    required this.name,
    required this.lguClass,
    required this.district,
    required this.status,
    required this.statusLabel,
    required this.confidence,
    required this.pricingModel,
    required this.pricingModelLabel,
    required this.pricingModelNote,
    required this.regulatedVehicles,
    required this.instrument,
    required this.spReview,
    required this.spReviewNote,
    required this.hasNumericSchedule,
    required this.rateSummary,
    required this.gaps,
    required this.relatedInstruments,
    required this.bands,
    this.baseIncludesKm,
    this.succeedingPerKm,
    this.discountRate,
    this.adjustmentMechanism = '',
    this.routeCount = 0,
  });

  final String id;
  final String name;
  final String lguClass;
  final String district;
  final String status;
  final String statusLabel;
  final String confidence;
  final String pricingModel;
  final String pricingModelLabel;
  final String pricingModelNote;
  final List<LguRegulatedVehicle> regulatedVehicles;
  final LguInstrument instrument;
  final String spReview;
  final String spReviewNote;
  final bool hasNumericSchedule;
  final String rateSummary;
  final List<String> gaps;
  final List<RelatedInstrument> relatedInstruments;
  final List<FuelBand> bands;
  final double? baseIncludesKm;
  final double? succeedingPerKm;
  final double? discountRate;
  final String adjustmentMechanism;
  final int routeCount;

  factory LguFareProfile.fromJson(Map<String, Object?> json) => LguFareProfile(
    id: _string(json['id']),
    name: _string(json['name']),
    lguClass: _string(json['lguClass']),
    district: _string(json['district']),
    status: _string(json['status']),
    statusLabel: _string(json['statusLabel'], 'Reference'),
    confidence: _string(json['confidence']),
    pricingModel: _string(json['pricingModel']),
    pricingModelLabel: _string(json['pricingModelLabel']),
    pricingModelNote: _string(json['pricingModelNote']),
    regulatedVehicles: <LguRegulatedVehicle>[
      for (final Map<String, Object?> entry in _maps(json['regulatedVehicles']))
        LguRegulatedVehicle.fromJson(entry),
    ],
    instrument: LguInstrument.fromJson(_map(json['instrument'])),
    spReview: _string(json['spReview']),
    spReviewNote: _string(json['spReviewNote']),
    hasNumericSchedule: json['hasNumericSchedule'] as bool? ?? false,
    rateSummary: _string(json['rateSummary']),
    gaps: <String>[
      for (final dynamic entry in (json['gaps'] as List<dynamic>? ?? const []))
        entry.toString(),
    ],
    relatedInstruments: <RelatedInstrument>[
      for (final Map<String, Object?> entry in _maps(json['relatedInstruments']))
        RelatedInstrument.fromJson(entry),
    ],
    bands: <FuelBand>[
      for (final Map<String, Object?> entry in _maps(json['bands']))
        FuelBand.fromJson(entry),
    ],
    baseIncludesKm: (json['baseIncludesKm'] as num?)?.toDouble(),
    succeedingPerKm: (json['succeedingPerKm'] as num?)?.toDouble(),
    discountRate: (json['discountRate'] as num?)?.toDouble(),
    adjustmentMechanism: _string(json['adjustmentMechanism']),
    routeCount: (json['routeCount'] as num?)?.toInt() ?? 0,
  );

  bool get isCity => lguClass == 'component_city' || lguClass == 'highly_urbanized_city';
}

class IntercityFareClass {
  const IntercityFareClass({
    required this.id,
    required this.label,
    required this.rateLabel,
    required this.computation,
  });

  final String id;
  final String label;
  final String rateLabel;
  final String computation;

  factory IntercityFareClass.fromJson(Map<String, Object?> json) =>
      IntercityFareClass(
        id: _string(json['id']),
        label: _string(json['label']),
        rateLabel: _string(json['rateLabel']),
        computation: _string(json['computation']),
      );
}

class IntercityMode {
  const IntercityMode({
    required this.vehicle,
    required this.body,
    required this.fareClass,
    required this.confidence,
    required this.evidence,
    this.regular,
    this.discounted,
  });

  final String vehicle;
  final String body;
  final String fareClass;
  final String confidence;
  final String evidence;
  final double? regular;
  final double? discounted;

  factory IntercityMode.fromJson(Map<String, Object?> json) => IntercityMode(
    vehicle: _string(json['vehicle']),
    body: _string(json['body']),
    fareClass: _string(json['fareClass']),
    confidence: _string(json['confidence']),
    evidence: _string(json['evidence']),
    regular: (json['regular'] as num?)?.toDouble(),
    discounted: (json['discounted'] as num?)?.toDouble(),
  );
}

class IntercityFare {
  const IntercityFare({
    required this.classId,
    required this.label,
    required this.regular,
    required this.discounted,
  });

  final String classId;
  final String label;
  final double regular;
  final double discounted;

  factory IntercityFare.fromJson(Map<String, Object?> json) => IntercityFare(
    classId: _string(json['classId']),
    label: _string(json['label']),
    regular: _double(json['regular']),
    discounted: _double(json['discounted']),
  );
}

class IntercityRoute {
  const IntercityRoute({
    required this.id,
    required this.fromId,
    required this.fromName,
    required this.toId,
    required this.toName,
    required this.roadKm,
    required this.note,
    required this.modes,
    required this.fares,
  });

  final String id;
  final String fromId;
  final String fromName;
  final String toId;
  final String toName;
  final double roadKm;
  final String note;
  final List<IntercityMode> modes;
  final List<IntercityFare> fares;

  factory IntercityRoute.fromJson(Map<String, Object?> json) => IntercityRoute(
    id: _string(json['id']),
    fromId: _string(json['fromId']),
    fromName: _string(json['fromName']),
    toId: _string(json['toId']),
    toName: _string(json['toName']),
    roadKm: _double(json['roadKm']),
    note: _string(json['note']),
    modes: <IntercityMode>[
      for (final Map<String, Object?> entry in _maps(json['modes']))
        IntercityMode.fromJson(entry),
    ],
    fares: <IntercityFare>[
      for (final Map<String, Object?> entry in _maps(json['fares']))
        IntercityFare.fromJson(entry),
    ],
  );

  bool matches(String query) {
    final String needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return fromName.toLowerCase().contains(needle) ||
        toName.toLowerCase().contains(needle) ||
        note.toLowerCase().contains(needle);
  }
}

class ObservedFare {
  const ObservedFare({
    required this.corridor,
    required this.vehicle,
    required this.body,
    required this.amount,
    required this.observed,
    required this.source,
    required this.caveat,
  });

  final String corridor;
  final String vehicle;
  final String body;
  final String amount;
  final String observed;
  final String source;
  final String caveat;

  factory ObservedFare.fromJson(Map<String, Object?> json) => ObservedFare(
    corridor: _string(json['corridor']),
    vehicle: _string(json['vehicle']),
    body: _string(json['body']),
    amount: _string(json['amount']),
    observed: _string(json['observed']),
    source: _string(json['source']),
    caveat: _string(json['caveat']),
  );
}

class ExcludedVehicle {
  const ExcludedVehicle({required this.id, required this.reason});

  final String id;
  final String reason;

  factory ExcludedVehicle.fromJson(Map<String, Object?> json) => ExcludedVehicle(
    id: _string(json['id']),
    reason: _string(json['reason']),
  );
}

class BodyStyleNote {
  const BodyStyleNote({required this.body, required this.note});

  final String body;
  final String note;

  factory BodyStyleNote.fromJson(Map<String, Object?> json) => BodyStyleNote(
    body: _string(json['body']),
    note: _string(json['note']),
  );
}

/// The hub-and-spoke LTFRB layer: 11 corridors from Butuan, priced per class.
class IntercityReference {
  const IntercityReference({
    required this.hubId,
    required this.hubName,
    required this.explanation,
    required this.distanceSource,
    required this.method,
    required this.rounding,
    required this.effectiveFrom,
    required this.temporaryValidUntil,
    required this.displayRequirementFrom,
    required this.temporaryGuideNote,
    required this.caveat,
    required this.discountNote,
    required this.classificationPrinciple,
    required this.bodyStyleNotes,
    required this.classes,
    required this.routes,
    required this.observedFares,
    required this.excludedVehicles,
    required this.openQuestions,
  });

  final String hubId;
  final String hubName;
  final String explanation;
  final String distanceSource;
  final String method;
  final double rounding;
  final String effectiveFrom;
  final String temporaryValidUntil;
  final String displayRequirementFrom;
  final String temporaryGuideNote;
  final String caveat;
  final String discountNote;
  final String classificationPrinciple;
  final List<BodyStyleNote> bodyStyleNotes;
  final List<IntercityFareClass> classes;
  final List<IntercityRoute> routes;
  final List<ObservedFare> observedFares;
  final List<ExcludedVehicle> excludedVehicles;
  final List<String> openQuestions;

  factory IntercityReference.fromJson(Map<String, Object?> json) =>
      IntercityReference(
        hubId: _string(json['hubId']),
        hubName: _string(json['hubName']),
        explanation: _string(json['explanation']),
        distanceSource: _string(json['distanceSource']),
        method: _string(json['method']),
        rounding: _double(json['rounding'], 0.25),
        effectiveFrom: _string(json['effectiveFrom']),
        temporaryValidUntil: _string(json['temporaryValidUntil']),
        displayRequirementFrom: _string(json['displayRequirementFrom']),
        temporaryGuideNote: _string(json['temporaryGuideNote']),
        caveat: _string(json['caveat']),
        discountNote: _string(_map(json['discount'])['note']),
        classificationPrinciple: _string(json['classificationPrinciple']),
        bodyStyleNotes: <BodyStyleNote>[
          for (final Map<String, Object?> entry in _maps(json['bodyStyleNotes']))
            BodyStyleNote.fromJson(entry),
        ],
        classes: <IntercityFareClass>[
          for (final Map<String, Object?> entry in _maps(json['classes']))
            IntercityFareClass.fromJson(entry),
        ],
        routes: <IntercityRoute>[
          for (final Map<String, Object?> entry in _maps(json['routes']))
            IntercityRoute.fromJson(entry),
        ],
        observedFares: <ObservedFare>[
          for (final Map<String, Object?> entry in _maps(json['observedFares']))
            ObservedFare.fromJson(entry),
        ],
        excludedVehicles: <ExcludedVehicle>[
          for (final Map<String, Object?> entry
              in _maps(json['excludedVehicles']))
            ExcludedVehicle.fromJson(entry),
        ],
        openQuestions: <String>[
          for (final dynamic entry
              in (json['openQuestions'] as List<dynamic>? ?? const []))
            entry.toString(),
        ],
      );
}

class FareReference {
  const FareReference({
    required this.cityId,
    required this.province,
    required this.retrieved,
    required this.scope,
    required this.matrix,
    required this.routes,
    this.driverMatrix = const FareMatrixSummary(
      effectiveFrom: '',
      source: '',
      notes: '',
      minimumRegularFare: 0,
      minimumDiscountedFare: 0,
      discountRate: 0.2,
      provisional: true,
    ),
    this.driverRoutes = const <FareRoute>[],
    required this.instruments,
    required this.lgus,
    required this.intercity,
    required this.places,
    required this.pricedGuides,
    required this.referenceOnlyGuides,
    required this.excludedGuides,
    required this.guidesEffectiveFrom,
    required this.guidesTemporaryUntil,
    required this.guidesOfficialFrom,
    required this.guideDiscountNote,
    required this.guideNote,
  });

  final String cityId;
  final String province;
  final String retrieved;
  final ProvinceScope scope;
  final FareMatrixSummary matrix;
  final List<FareRoute> routes;

  /// The CTFRB board matrix of 24 September 2026, presented to drivers.
  /// Empty when the pack carries only the posted ordinance tariff.
  final FareMatrixSummary driverMatrix;
  final List<FareRoute> driverRoutes;
  final List<FareInstrument> instruments;
  final List<LguFareProfile> lgus;
  final IntercityReference intercity;
  final List<FarePlace> places;
  final List<NationalGuide> pricedGuides;
  final List<ExcludedGuide> referenceOnlyGuides;
  final List<ExcludedGuide> excludedGuides;
  final String guidesEffectiveFrom;
  final String guidesTemporaryUntil;
  final String guidesOfficialFrom;
  final String guideDiscountNote;
  final String guideNote;

  factory FareReference.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> guides =
        (json['nationalGuides'] as Map?)?.cast<String, Object?>() ?? const {};
    List<ExcludedGuide> excluded(Object? value) => <ExcludedGuide>[
      for (final dynamic entry in (value as List<dynamic>? ?? const []))
        ExcludedGuide.fromJson((entry as Map).cast<String, Object?>()),
    ];

    return FareReference(
      cityId: _string(json['cityId']),
      province: _string(json['province']),
      retrieved: _string(json['retrieved']),
      scope: ProvinceScope.fromJson(
        (json['scope'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      matrix: FareMatrixSummary.fromJson(
        (json['fareMatrix'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      routes: <FareRoute>[
        for (final dynamic entry
            in (json['routes'] as List<dynamic>? ?? const []))
          FareRoute.fromJson((entry as Map).cast<String, Object?>()),
      ],
      driverMatrix: FareMatrixSummary.fromJson(
        (json['driverMatrix'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      driverRoutes: <FareRoute>[
        for (final dynamic entry
            in (json['driverRoutes'] as List<dynamic>? ?? const []))
          FareRoute.fromJson((entry as Map).cast<String, Object?>()),
      ],
      instruments: <FareInstrument>[
        for (final dynamic entry
            in (json['instruments'] as List<dynamic>? ?? const []))
          FareInstrument.fromJson((entry as Map).cast<String, Object?>()),
      ],
      lgus: <LguFareProfile>[
        for (final dynamic entry
            in (json['lgus'] as List<dynamic>? ?? const []))
          LguFareProfile.fromJson((entry as Map).cast<String, Object?>()),
      ],
      intercity: IntercityReference.fromJson(
        (json['intercity'] as Map?)?.cast<String, Object?>() ?? const {},
      ),
      places: <FarePlace>[
        for (final dynamic entry
            in (json['places'] as List<dynamic>? ?? const []))
          FarePlace.fromJson((entry as Map).cast<String, Object?>()),
      ],
      pricedGuides: <NationalGuide>[
        for (final dynamic entry
            in (guides['priced'] as List<dynamic>? ?? const []))
          NationalGuide.fromJson((entry as Map).cast<String, Object?>()),
      ],
      referenceOnlyGuides: excluded(guides['referenceOnly']),
      excludedGuides: excluded(guides['excluded']),
      guidesEffectiveFrom: _string(guides['effectiveFrom']),
      guidesTemporaryUntil: _string(guides['temporaryValidUntil']),
      guidesOfficialFrom: _string(guides['officialFrom']),
      guideDiscountNote: _string(guides['discountNote']),
      guideNote: _string(guides['note']),
    );
  }

  /// Routes matching [query], preserving the printed row order.
  /// The route table the current audience reads: the posted 2020 ordinance
  /// tariff for LGU personnel, the 24 September 2026 board matrix for drivers.
  /// Falls back to the ordinance rows when no driver table is bundled.
  List<FareRoute> routesFor({required bool driver}) =>
      driver && driverRoutes.isNotEmpty ? driverRoutes : routes;

  /// The summary that introduces [routesFor].
  FareMatrixSummary matrixFor({required bool driver}) =>
      driver && driverRoutes.isNotEmpty ? driverMatrix : matrix;

  List<FareRoute> search(String query, {bool driver = false}) => <FareRoute>[
    for (final FareRoute route in routesFor(driver: driver))
      if (route.matches(query)) route,
  ];

  /// Exact printed row for a pair, direction-insensitive (the table applies
  /// both ways). Returns null when the table has no row for the pair.
  FareRoute? routeFor(String from, String to) {
    final String a = from.trim().toLowerCase();
    final String b = to.trim().toLowerCase();
    for (final FareRoute route in routes) {
      final String f = route.from.toLowerCase();
      final String t = route.to.toLowerCase();
      if ((f.contains(a) && t.contains(b)) ||
          (f.contains(b) && t.contains(a))) {
        return route;
      }
    }
    return null;
  }

  /// One LGU from the 12-LGU inventory.
  LguFareProfile? lguFor(String id) {
    for (final LguFareProfile lgu in lgus) {
      if (lgu.id == id) return lgu;
    }
    return null;
  }

  /// Every bundled place matching [query], LGU name included so the same
  /// barangay name in two towns stays distinguishable.
  List<FarePlace> searchPlaces(String query) => <FarePlace>[
    for (final FarePlace place in places)
      if (place.matches(query)) place,
  ];

  /// Intercity corridors matching [query] by either endpoint.
  List<IntercityRoute> searchIntercity(String query) => <IntercityRoute>[
    for (final IntercityRoute route in intercity.routes)
      if (route.matches(query)) route,
  ];
}

