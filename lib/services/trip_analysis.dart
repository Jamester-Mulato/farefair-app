/// On-device trip analysis.
///
/// This is the same rule set the backend runs, cut down to what a persisted
/// [TripRecord] actually contains. It is pure Dart: no network, no clock, no
/// randomness, so the same trip always produces the same verdict. The optional
/// provider call on the server can only re-word these findings; it never
/// replaces them, and everything here keeps working in airplane mode.
///
/// Codes are shared with `backend/src/lib/trip-analysis.js` so both sides can
/// be compared with the same fixtures.
library;

import 'dart:math' as math;

import '../models/trip_record.dart';
import 'fare_instrument_catalog.dart';

/// Risk ladder, ordered. Higher index wins when two verdicts are merged.
enum TripRisk {
  clear('Clear', 'No rule fired'),
  watch('Watch', 'Minor note'),
  review('Review', 'Needs verification'),
  serious('Serious', 'Escalate');

  const TripRisk(this.label, this.caption);

  final String label;
  final String caption;
}

/// What a person should do with the record.
enum TripAction {
  none('No action'),
  monitor('Monitor'),
  verifyRecord('Verify the record'),
  contactOperator('Contact the operator'),
  escalate('Escalate');

  const TripAction(this.label);

  final String label;
}

/// Severity of a single finding.
enum TripSeverity {
  low('low'),
  medium('medium'),
  high('high');

  const TripSeverity(this.code);

  final String code;
}

/// One explainable observation about a trip. [evidence] holds the exact field
/// and value the sentence was derived from, so a reviewer can check it without
/// trusting the prose.
class TripFinding {
  const TripFinding({
    required this.code,
    required this.label,
    required this.severity,
    required this.detail,
    required this.evidence,
    this.informational = false,
  });

  final String code;
  final String label;
  final TripSeverity severity;
  final String detail;
  final Map<String, Object?> evidence;

  /// Informational findings are shown but never raise the risk level.
  final bool informational;
}

/// Breadcrumb measurements used by [analyzeTripRecord].
class TripAnalysisFacts {
  const TripAnalysisFacts({
    required this.points,
    required this.hasBreadcrumbs,
    required this.hasTimestamps,
    required this.pathKm,
    required this.straightKm,
    required this.detourRatio,
    required this.maxGapMeters,
    required this.gapsOver400m,
    required this.avgSpeedKph,
    required this.maxSpeedKph,
    required this.spanMinutes,
    required this.declaredDistanceKm,
    required this.durationSeconds,
  });

  final int points;
  final bool hasBreadcrumbs;
  final bool hasTimestamps;
  final double pathKm;
  final double straightKm;
  final double? detourRatio;
  final int maxGapMeters;
  final int gapsOver400m;
  final double? avgSpeedKph;
  final double? maxSpeedKph;
  final double spanMinutes;
  final double declaredDistanceKm;
  final int durationSeconds;
}

/// The complete, offline verdict shown in the trip replay sheet.
class TripAnalysis {
  const TripAnalysis({
    required this.risk,
    required this.action,
    required this.headline,
    required this.summary,
    required this.confidence,
    required this.findings,
    required this.checks,
    required this.facts,
  });

  final TripRisk risk;
  final TripAction action;
  final String headline;
  final String summary;
  final double confidence;
  final List<TripFinding> findings;
  final List<String> checks;
  final TripAnalysisFacts facts;

  /// Always `rules`: this analysis is computed on the device.
  String get engine => 'rules';

  /// True because no provider, socket or cache is involved.
  bool get offline => true;

  TripFinding? get topFinding => findings.isEmpty ? null : findings.first;
}

const int kGapThresholdMeters = 400;
const int kSparseBreadcrumbs = 4;
const int kMaxSamplesForTiming = 3;

/// Analyse a recorded trip without touching the network.
TripAnalysis analyzeTripRecord(TripRecord trip) {
  final facts = _measure(trip);
  final findings = _findings(trip, facts);
  final actionable = findings
      .where((finding) => !finding.informational)
      .toList(growable: false);
  final risk = _riskFrom(actionable);

  return TripAnalysis(
    risk: risk,
    action: _actionFor(risk),
    headline: _headline(facts, actionable),
    summary: _summary(trip, facts, actionable),
    confidence: _confidence(facts),
    findings: findings,
    checks: actionable
        .take(3)
        .map((finding) => _checkFor(finding))
        .toList(growable: false),
    facts: facts,
  );
}

TripAnalysisFacts _measure(TripRecord trip) {
  final List<RoutePoint> usable = trip.routePoints
      .where((point) => point.lat.isFinite && point.lng.isFinite)
      .toList(growable: false);

  if (usable.length < 2) {
    return TripAnalysisFacts(
      points: usable.length,
      hasBreadcrumbs: usable.isNotEmpty,
      hasTimestamps: false,
      pathKm: 0,
      straightKm: 0,
      detourRatio: null,
      maxGapMeters: 0,
      gapsOver400m: 0,
      avgSpeedKph: null,
      maxSpeedKph: null,
      spanMinutes: trip.durationSeconds / 60,
      declaredDistanceKm: trip.distanceKm,
      durationSeconds: trip.durationSeconds,
    );
  }

  double pathMeters = 0;
  int maxGap = 0;
  int gaps = 0;
  double maxSpeed = 0;
  double totalSeconds = 0;
  int timedPoints = 0;

  for (int index = 1; index < usable.length; index += 1) {
    final RoutePoint previous = usable[index - 1];
    final RoutePoint current = usable[index];
    final double meters = _haversine(previous, current);
    pathMeters += meters;
    if (meters > maxGap) maxGap = meters.round();
    if (meters > kGapThresholdMeters) gaps += 1;

    final int? from = previous.recordedAtMs;
    final int? to = current.recordedAtMs;
    if (from != null && to != null) {
      final double seconds = (to - from) / 1000;
      if (seconds > 0) {
        timedPoints += 1;
        totalSeconds += seconds;
        if (seconds >= kMaxSamplesForTiming) {
          final double kph = (meters / 1000) / (seconds / 3600);
          if (kph > maxSpeed) maxSpeed = kph;
        }
      }
    }
  }

  final double straightMeters = _haversine(usable.first, usable.last);
  final double spanMinutes = totalSeconds > 0
      ? totalSeconds / 60
      : trip.durationSeconds / 60;

  return TripAnalysisFacts(
    points: usable.length,
    hasBreadcrumbs: true,
    hasTimestamps: timedPoints == usable.length - 1,
    pathKm: _round(pathMeters / 1000, 2),
    straightKm: _round(straightMeters / 1000, 2),
    detourRatio: straightMeters > 100
        ? _round(pathMeters / straightMeters, 2)
        : null,
    maxGapMeters: maxGap,
    gapsOver400m: gaps,
    avgSpeedKph: spanMinutes > 0 && pathMeters > 0
        ? _round(pathMeters / 1000 / (spanMinutes / 60), 1)
        : null,
    maxSpeedKph: maxSpeed > 0 ? _round(maxSpeed, 1) : null,
    spanMinutes: _round(spanMinutes, 1),
    declaredDistanceKm: trip.distanceKm,
    durationSeconds: trip.durationSeconds,
  );
}

List<TripFinding> _findings(TripRecord trip, TripAnalysisFacts facts) {
  final List<TripFinding> findings = <TripFinding>[];

  if (!facts.hasBreadcrumbs || facts.points < 2) {
    findings.add(
      TripFinding(
        code: 'gps_missing',
        label: 'No usable GPS trail',
        severity: TripSeverity.low,
        detail: 'This trip was saved without a usable breadcrumb trail, so the recorded distance cannot be checked against the path.',
        evidence: <String, Object?>{'points': facts.points},
      ),
    );
  } else {
    if (facts.points < kSparseBreadcrumbs) {
      findings.add(
        TripFinding(
          code: 'gps_sparse',
          label: 'Sparse GPS trail',
          severity: TripSeverity.low,
          detail:
              'Only ${facts.points} breadcrumbs were stored; a checkable trail needs at least $kSparseBreadcrumbs.',
          evidence: <String, Object?>{'points': facts.points},
        ),
      );
    }

    if (facts.maxGapMeters >= kGapThresholdMeters) {
      findings.add(
        TripFinding(
          code: 'gps_gap',
          label: 'GPS gap',
          severity: facts.maxGapMeters >= 2000
              ? TripSeverity.high
              : TripSeverity.medium,
          detail:
              'The largest jump between consecutive breadcrumbs is ${facts.maxGapMeters} m, above the $kGapThresholdMeters m threshold.',
          evidence: <String, Object?>{
            'maxGapMeters': facts.maxGapMeters,
            'gapsOver400m': facts.gapsOver400m,
          },
        ),
      );
    }

    final double? maxSpeed = facts.maxSpeedKph;
    final double? avgSpeed = facts.avgSpeedKph;
    if (maxSpeed != null && maxSpeed > 90) {
      findings.add(
        TripFinding(
          code: 'gps_speed',
          label: 'Implausible speed',
          severity: maxSpeed > 120 ? TripSeverity.high : TripSeverity.medium,
          detail:
              'The fastest bracketed speed is ${_one(maxSpeed)} km/h, which this kind of trip does not reach.',
          evidence: <String, Object?>{'maxSpeedKph': maxSpeed},
        ),
      );
    } else if (avgSpeed != null && avgSpeed > 60) {
      findings.add(
        TripFinding(
          code: 'gps_speed',
          label: 'Implausible speed',
          severity: TripSeverity.medium,
          detail:
              'The average speed is ${_one(avgSpeed)} km/h, above the 60 km/h ceiling used for these trips.',
          evidence: <String, Object?>{'avgSpeedKph': avgSpeed},
        ),
      );
    }

    if (trip.distanceKm >= 1 &&
        facts.pathKm > 0 &&
        facts.pathKm < trip.distanceKm * 0.4) {
      findings.add(
        TripFinding(
          code: 'path_short',
          label: 'Trail shorter than the route',
          severity: TripSeverity.medium,
          detail:
              'The saved trail covers ${_two(facts.pathKm)} km against a recorded ${_two(trip.distanceKm)} km route, so it does not support the distance that was priced.',
          evidence: <String, Object?>{
            'pathKm': facts.pathKm,
            'distanceKm': trip.distanceKm,
          },
        ),
      );
    }

    final double? ratio = facts.detourRatio;
    if (ratio != null && ratio > 2.5) {
      findings.add(
        TripFinding(
          code: 'path_detour',
          label: 'Trail much longer than direct',
          severity: TripSeverity.medium,
          detail:
              'The trail is ${_two(ratio)} times the straight-line distance, which suggests a detour or GPS drift.',
          evidence: <String, Object?>{
            'detourRatio': ratio,
            'pathKm': facts.pathKm,
            'straightKm': facts.straightKm,
          },
        ),
      );
    }
  }

  if (trip.durationSeconds <= 0) {
    findings.add(
      const TripFinding(
        code: 'duration_zero',
        label: 'Zero recorded duration',
        severity: TripSeverity.low,
        detail: 'The trip records no elapsed time, so speed and travel-time checks could not run.',
        evidence: <String, Object?>{'durationSeconds': 0},
      ),
    );
  }

  if (trip.isDiscounted) {
    findings.add(
      TripFinding(
        code: 'discount_applied',
        label: 'Discount applied',
        severity: TripSeverity.low,
        detail:
            'A ${(FareInstrumentCatalog.forTrip(trip).discountRate * 100).round()}% '
            'discount is applied in the stored fare range.',
        evidence: <String, Object?>{'discount': true},
        informational: true,
      ),
    );
  }

  return List<TripFinding>.unmodifiable(findings);
}

TripRisk _riskFrom(List<TripFinding> findings) {
  if (findings.any((finding) => finding.severity == TripSeverity.high)) {
    return TripRisk.serious;
  }
  if (findings.any((finding) => finding.severity == TripSeverity.medium)) {
    return TripRisk.review;
  }
  if (findings.isNotEmpty) return TripRisk.watch;
  return TripRisk.clear;
}

TripAction _actionFor(TripRisk risk) => switch (risk) {
  TripRisk.serious => TripAction.escalate,
  TripRisk.review => TripAction.verifyRecord,
  TripRisk.watch => TripAction.monitor,
  TripRisk.clear => TripAction.none,
};

double _confidence(TripAnalysisFacts facts) {
  double value = 0.5;
  if (facts.points >= 8) value += 0.2;
  if (facts.hasBreadcrumbs) value += 0.1;
  if (facts.hasTimestamps) value += 0.1;
  if (facts.durationSeconds > 0) value += 0.1;
  return _round(math.min(0.9, value), 2);
}

String _headline(TripAnalysisFacts facts, List<TripFinding> actionable) {
  if (actionable.isNotEmpty) return actionable.first.detail;
  if (!facts.hasBreadcrumbs) {
    return 'The recorded fare stands, but no GPS trail was saved to cross-check the distance.';
  }
  return 'The record looks consistent: the trail is continuous and no rule fired.';
}

String _summary(
  TripRecord trip,
  TripAnalysisFacts facts,
  List<TripFinding> actionable,
) {
  if (actionable.isNotEmpty) {
    final int count = actionable.length;
    return '$count finding${count == 1 ? '' : 's'} on this trip. '
        '${actionable.first.detail}';
  }
  return 'No rule fired. ${facts.points} breadcrumbs cover '
      '${_two(facts.pathKm)} km against a recorded '
      '${_two(trip.distanceKm)} km route, for a saved fare range of '
      '${_peso(trip.minCalculatedFare)} – ${_peso(trip.maxCalculatedFare)}.';
}

String _checkFor(TripFinding finding) => switch (finding.code) {
  'gps_missing' || 'gps_sparse' =>
    'Record the trip with live GPS and keep the app open while riding.',
  'gps_gap' => 'Check the phone signal along this corridor.',
  'gps_speed' => 'Confirm the vehicle and the recorded speed.',
  'path_short' ||
  'path_detour' => 'Re-record the trip or correct the distance.',
  'duration_zero' => 'Enter the actual trip duration.',
  _ => 'Verify ${finding.label.toLowerCase()}.',
};

double _haversine(RoutePoint a, RoutePoint b) {
  const double radius = 6371000;
  double toRad(double degrees) => degrees * math.pi / 180;

  final double dLat = toRad(b.lat - a.lat);
  final double dLng = toRad(b.lng - a.lng);
  final double lat1 = toRad(a.lat);
  final double lat2 = toRad(b.lat);
  final double h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLng / 2), 2);
  return 2 * radius * math.asin(math.min(1, math.sqrt(h)));
}

double _round(double value, int decimals) {
  final double factor = math.pow(10, decimals).toDouble();
  return (value * factor).roundToDouble() / factor;
}

String _one(double value) => value.toStringAsFixed(1);

String _two(double value) => value.toStringAsFixed(2);

String _peso(double value) => 'PHP ${value.toStringAsFixed(2)}';
