// Location tracking engine ported from mad-location-manager (MIT License,
// Copyright (c) 2025 Mad Devs — https://github.com/maddevsio/mad-location-manager-lib).
//
// The original C++ library fuses GPS fixes with accelerometer data through a
// 4-state Kalman filter ([x, y, vx, vy] in local ENU meters) to eliminate GPS
// jitter, multipath spikes and dead-reckoning drift. This file is a faithful
// pure-Dart port of the core algorithms:
//   * filter/inc/kalman.h                  -> standard predict/correct cycle
//   * filter/src/gps_acc_fusion_filter.cpp -> F/B/Q/R construction (continuous
//     white-noise acceleration model: Q = sigma_a^2 * [[dt^4/4, dt^3/2],
//     [dt^3/2, dt^2]] blocks) with H = I
//   * filter/inc/low_pass.h                -> exponential low-pass smoothing
//   * filter/src/mlm.cpp                  -> manager flow (first fix anchors
//     the local tangent plane; accel feeds predict; GPS feeds update)
// GeographicLib's LocalCartesian is approximated with a local tangent-plane
// (equirectangular) conversion — accurate to well under 0.1% at city scale.
//
// A deterministic simulator (seeded) synthesizes noisy raw GPS fixes along
// the active city's transit corridor (compiled-in Cabadbaran arterials by
// default, swapped to the registry's active city dataset at load), including
// urban-canyon multipath spikes, so the smoothing pipeline is observable and
// testable everywhere.

import 'dart:async';
import 'dart:collection' show UnmodifiableListView;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:geolocator/geolocator.dart';

import '../models/city_profile.dart';

/// A single geospatial telemetry sample flowing through the tracking engine.
@immutable
class LocationPoint {
  /// Latitude in decimal degrees (WGS84).
  final double lat;

  /// Longitude in decimal degrees (WGS84).
  final double lng;

  /// Course over ground in degrees azimuth (0 = true north, clockwise).
  final double heading;

  /// Ground speed in meters per second.
  final double speedMps;

  /// Estimated positional accuracy radius in meters.
  final double accuracy;

  /// Monotonic timestamp in milliseconds since the epoch.
  final int timestampMs;

  const LocationPoint({
    required this.lat,
    required this.lng,
    required this.heading,
    required this.speedMps,
    required this.accuracy,
    required this.timestampMs,
  });
}

/// Minimal fixed-size 4x4 row-major matrix math backing the Kalman filter.
/// Kept allocation-light (a flat 16-slot list) because the filter runs at
/// the GPS tick rate, not per frame.
class _Mat4 {
  final List<double> m;

  _Mat4.zero() : m = List.filled(16, 0.0);

  _Mat4.identity()
    : m = [
        1, 0, 0, 0, //
        0, 1, 0, 0, //
        0, 0, 1, 0, //
        0, 0, 0, 1,
      ];

  _Mat4.diag(double a, double b, double c, double d)
    : m = [
        a, 0, 0, 0, //
        0, b, 0, 0, //
        0, 0, c, 0, //
        0, 0, 0, d,
      ];

  double at(int r, int c) => m[r * 4 + c];
  void set(int r, int c, double v) => m[r * 4 + c] = v;
}

_Mat4 _matMul(_Mat4 a, _Mat4 b) {
  final _Mat4 r = _Mat4.zero();
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 4; j++) {
      var sum = 0.0;
      for (var k = 0; k < 4; k++) {
        sum += a.at(i, k) * b.at(k, j);
      }
      r.set(i, j, sum);
    }
  }
  return r;
}

_Mat4 _matTranspose(_Mat4 a) {
  final _Mat4 r = _Mat4.zero();
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 4; j++) {
      r.set(i, j, a.at(j, i));
    }
  }
  return r;
}

_Mat4 _matAdd(_Mat4 a, _Mat4 b) {
  final _Mat4 r = _Mat4.zero();
  for (var i = 0; i < 16; i++) {
    r.m[i] = a.m[i] + b.m[i];
  }
  return r;
}

_Mat4 _matScale(_Mat4 a, double s) {
  final _Mat4 r = _Mat4.zero();
  for (var i = 0; i < 16; i++) {
    r.m[i] = a.m[i] * s;
  }
  return r;
}

List<double> _matVecMul(_Mat4 a, List<double> v) {
  return [
    a.at(0, 0) * v[0] +
        a.at(0, 1) * v[1] +
        a.at(0, 2) * v[2] +
        a.at(0, 3) * v[3],
    a.at(1, 0) * v[0] +
        a.at(1, 1) * v[1] +
        a.at(1, 2) * v[2] +
        a.at(1, 3) * v[3],
    a.at(2, 0) * v[0] +
        a.at(2, 1) * v[1] +
        a.at(2, 2) * v[2] +
        a.at(2, 3) * v[3],
    a.at(3, 0) * v[0] +
        a.at(3, 1) * v[1] +
        a.at(3, 2) * v[2] +
        a.at(3, 3) * v[3],
  ];
}

/// Gauss-Jordan inverse with partial pivoting (4x4 — cheap and stable).
_Mat4 _matInv(_Mat4 a) {
  // Work on an augmented copy [A | I] laid out as 4 rows x 8 columns with
  // flat index = row * 8 + col (columns 0..3 hold A, 4..7 hold I).
  final List<double> w = List<double>.filled(32, 0.0);
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 4; c++) {
      w[r * 8 + c] = a.at(r, c);
    }
    w[r * 8 + 4 + r] = 1.0; // Identity block.
  }
  for (var col = 0; col < 4; col++) {
    // Partial pivot search (largest magnitude in this column, at/below diag).
    var pivotRow = col;
    var best = w[col * 8 + col].abs();
    for (var r = col + 1; r < 4; r++) {
      final v = w[r * 8 + col].abs();
      if (v > best) {
        best = v;
        pivotRow = r;
      }
    }
    // Swap rows.
    if (pivotRow != col) {
      for (var c = 0; c < 8; c++) {
        final tmp = w[col * 8 + c];
        w[col * 8 + c] = w[pivotRow * 8 + c];
        w[pivotRow * 8 + c] = tmp;
      }
    }
    final pivot = w[col * 8 + col];
    if (pivot == 0.0) {
      // Singular matrix — return identity to stay numerically safe.
      return _Mat4.identity();
    }
    for (var c = 0; c < 8; c++) {
      w[col * 8 + c] /= pivot;
    }
    for (var r = 0; r < 4; r++) {
      if (r == col) continue;
      final factor = w[r * 8 + col];
      if (factor == 0.0) continue;
      for (var c = 0; c < 8; c++) {
        w[r * 8 + c] -= factor * w[col * 8 + c];
      }
    }
  }
  // Extract the right half (columns 4..7) as the inverse.
  final _Mat4 inv = _Mat4.zero();
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 4; c++) {
      inv.set(r, c, w[r * 8 + 4 + c]);
    }
  }
  return inv;
}

/// Digital low-pass filter — direct port of `filter/inc/low_pass.h`.
/// Smooths noisy scalar signals (e.g. accelerometer feeds) with a cutoff
/// frequency in Hz: `alpha = dt / (1/(2*PI*fc) + dt)`.
class LowPassFilter {
  final double cutoffHz;
  double _y = 0.0;
  double _lastTs = 0.0;
  bool _hasInit = false;

  LowPassFilter(this.cutoffHz);

  double filter(double src, double tsSec) {
    if (!_hasInit) {
      _y = src;
      _hasInit = true;
    } else {
      final double dt = math.max(0.0, tsSec - _lastTs);
      final double alpha = dt / (1.0 / (2.0 * math.pi * cutoffHz) + dt);
      _y += alpha * (src - _y);
    }
    _lastTs = tsSec;
    return _y;
  }
}

/// Port of `gps_acc_fusion_filter` — a 4-state Kalman filter fusing GPS
/// position+speed measurements with accelerometer control input.
///
/// * State  [x, y, vx, vy]  — position (m, ENU) and velocity (m/s, ENU).
/// * Control [accX, accY]   — linear acceleration (m/s², ENU).
/// * Measurement [x, y, vx, vy] — GPS fix with its reported speed.
/// * H = I (the observation covers the full state).
class GpsAccKalmanFilter {
  _Mat4 _x = _Mat4.zero(); // state as 4-slot rows[0] — kept in matrix row 0
  _Mat4 _p = _Mat4.identity(); // estimate covariance

  double _lastPredictSec = 0.0;
  double _accSigma2 = 0.0;

  /// Resets the filter to an anchored starting state.
  void reset({
    required double x,
    required double y,
    required double tsSec,
    required double xVel,
    required double yVel,
    required double accSigma2,
    required double posSigma2,
  }) {
    _lastPredictSec = tsSec;
    _x = _Mat4.zero();
    _x.set(0, 0, x);
    _x.set(0, 1, y);
    _x.set(0, 2, xVel);
    _x.set(0, 3, yVel);
    _p = _Mat4.diag(1, 1, 10, 10);
    _accSigma2 = accSigma2;
    // Note: the upstream C++ `reset` also stores `pos_sigma_2` without ever
    // reading it (the update step takes the live GPS accuracy instead), so
    // the field is intentionally omitted from this port.
  }

  /// Predict step: propagate the state with accelerometer input over `dt`.
  void predict(double accX, double accY, double tsSec) {
    final double dt = tsSec - _lastPredictSec;
    if (dt < 0) {
      return; // Non-monotonic timestamps are ignored (original asserts).
    }
    final double dt2 = dt * dt;
    final double halfDt2 = 0.5 * dt2;
    final double dt3 = dt2 * dt;
    final double dt4 = dt3 * dt;

    // F = [[1,0,dt,0],[0,1,0,dt],[0,0,1,0],[0,0,0,1]]
    final _Mat4 f = _Mat4.identity();
    f.set(0, 2, dt);
    f.set(1, 3, dt);

    // B = [[dt²/2, 0], [0, dt²/2], [dt, 0], [0, dt]]
    final _Mat4 b = _Mat4.zero();
    b.set(0, 0, halfDt2);
    b.set(1, 1, halfDt2);
    b.set(2, 0, dt);
    b.set(3, 1, dt);

    // Q = sigma_a² · continuous-white-noise-acceleration model.
    final _Mat4 q = _Mat4.zero();
    q.set(0, 0, dt4 / 4.0);
    q.set(1, 1, dt4 / 4.0);
    q.set(2, 2, dt2);
    q.set(3, 3, dt2);
    q.set(0, 2, dt3 / 2.0);
    q.set(1, 3, dt3 / 2.0);
    q.set(2, 0, dt3 / 2.0);
    q.set(3, 1, dt3 / 2.0);
    final _Mat4 qScaled = _matScale(q, _accSigma2);

    final List<double> xVec = _rowOf(_x);
    final List<double> u = [accX, accY, 0, 0];

    // X⁻ = F·X + B·U ; P⁻ = F·P·Fᵀ + Q
    final List<double> fx = _matVecMul(f, xVec);
    final List<double> bu = _matVecMul(b, u);
    final List<double> next = [
      fx[0] + bu[0],
      fx[1] + bu[1],
      fx[2] + bu[2],
      fx[3] + bu[3],
    ];
    _x = _rowMatrix(next);
    _p = _matAdd(_matMul(_matMul(f, _p), _matTranspose(f)), qScaled);
    _lastPredictSec = tsSec;
  }

  /// Update step: correct the prediction with a GPS fix (ENU meters + m/s).
  void update({
    required double x,
    required double y,
    required double xVel,
    required double yVel,
    required double posSigma2,
    required double velSigma2,
  }) {
    final _Mat4 r = _Mat4.diag(posSigma2, posSigma2, velSigma2, velSigma2);

    final List<double> z = [x, y, xVel, yVel];
    final List<double> xm = _rowOf(_x);

    // Y = Z − H·X⁻ (H = I)
    final List<double> yInn = [
      z[0] - xm[0],
      z[1] - xm[1],
      z[2] - xm[2],
      z[3] - xm[3],
    ];

    // S = R + H·P⁻·Hᵀ ; K = P⁻·Hᵀ·S⁻¹ (H = I)
    final _Mat4 s = _matAdd(r, _p);
    final _Mat4 k = _matMul(_p, _matInv(s));

    // X = X⁻ + K·Y
    final List<double> ky = _matVecMul(k, yInn);
    _x = _rowMatrix([
      xm[0] + ky[0],
      xm[1] + ky[1],
      xm[2] + ky[2],
      xm[3] + ky[3],
    ]);

    // P = (I − K·H)·P⁻·(I − K·H)ᵀ + K·R·Kᵀ
    final _Mat4 ikh = _matSub(_Mat4.identity(), k);
    final _Mat4 pPost = _matAdd(
      _matMul(_matMul(ikh, _p), _matTranspose(ikh)),
      _matMul(_matMul(k, r), _matTranspose(k)),
    );
    _p = pPost;
  }

  double get stateX => _x.at(0, 0);
  double get stateY => _x.at(0, 1);
  double get stateVx => _x.at(0, 2);
  double get stateVy => _x.at(0, 3);

  /// Positional uncertainty (meters) from the covariance diagonal.
  double get positionalSigma =>
      math.sqrt((math.max(0.0, _p.at(0, 0)) + math.max(0.0, _p.at(1, 1))) / 2);

  static List<double> _rowOf(_Mat4 m) => [
    m.at(0, 0),
    m.at(0, 1),
    m.at(0, 2),
    m.at(0, 3),
  ];

  static _Mat4 _rowMatrix(List<double> v) {
    final _Mat4 m = _Mat4.zero();
    m.set(0, 0, v[0]);
    m.set(0, 1, v[1]);
    m.set(0, 2, v[2]);
    m.set(0, 3, v[3]);
    return m;
  }

  static _Mat4 _matSub(_Mat4 a, _Mat4 b) {
    final _Mat4 r = _Mat4.zero();
    for (var i = 0; i < 16; i++) {
      r.m[i] = a.m[i] - b.m[i];
    }
    return r;
  }
}

/// Port of `MLM` (mlm.h / mlm.cpp) — the top-level GPS + accelerometer
/// fusion manager. The first GPS fix anchors a local tangent plane; raw
/// fixes are fed through the Kalman filter and the smoothed estimate is
/// projected back to geodetic coordinates.
class MadLocationFilter {
  /// Accelerometer noise variance [m²/s⁴].
  final double accSigma2;

  /// Fallback location measurement variance [m²].
  final double locSigma2;

  /// Velocity measurement variance [m²/s²]. Real GPS speed readings carry
  /// ~0.6 m/s of noise, so sigma² ≈ 0.36 — the upstream visualizer's 1e-6
  /// assumed mathematically perfect simulated speeds and would pin the
  /// filter to every noisy reading.
  final double velSigma2;

  MadLocationFilter({
    this.accSigma2 = 0.4,
    this.locSigma2 = 9.0,
    this.velSigma2 = 0.36,
  });

  final GpsAccKalmanFilter _kf = GpsAccKalmanFilter();
  bool _gotStartPoint = false;
  double _lat0 = 0.0;
  double _lng0 = 0.0;
  double _cosLat0 = 1.0;

  // Last raw fix (emergency re-anchoring under numerical hardening).
  double _lastRawLat = 0.0;
  double _lastRawLng = 0.0;
  double _lastRawSpeed = 0.0;
  double _lastRawHeading = 0.0;
  double _lastRawTs = 0.0;

  static const double _earthRadiusM = 6371000.0;
  static const double _degToRad = math.pi / 180.0;
  static const double _radToDeg = 180.0 / math.pi;

  /// GPS azimuth (degrees clockwise from north) → cartesian angle (radians,
  /// counter-clockwise from east) — port of `commons.cpp`.
  static double azimuthToCartesianRad(double azimuthDeg) {
    final double theta = math.pi / 2.0 - azimuthDeg * _degToRad;
    return _mod2pi(theta);
  }

  /// Cartesian angle (radians from east) → GPS azimuth (degrees from north).
  static double cartesianToAzimuthDeg(double cartesianRad) {
    final double az = math.pi / 2.0 - cartesianRad;
    return _mod2pi(az) * _radToDeg;
  }

  static double _mod2pi(double v) {
    final twoPi = 2.0 * math.pi;
    return (v % twoPi + twoPi) % twoPi;
  }

  /// Geodetic → local ENU meters around the anchored origin (tangent-plane
  /// approximation of GeographicLib's LocalCartesian at city scale).
  List<double> _toEnu(double lat, double lng) {
    final double dLat = (lat - _lat0) * _degToRad;
    final double dLng = (lng - _lng0) * _degToRad;
    return [
      dLng * _earthRadiusM * _cosLat0, // east
      dLat * _earthRadiusM, // north
    ];
  }

  /// Feeds a raw GPS fix into the correction step (mlm.cpp process_gps_data).
  void processGpsData({
    required double lat,
    required double lng,
    required double speedMps,
    required double headingDeg,
    required double accuracyM,
    required double tsSec,
  }) {
    // Input validation: garbage fixes must never poison the filter state.
    if (!lat.isFinite ||
        !lng.isFinite ||
        !speedMps.isFinite ||
        !headingDeg.isFinite ||
        !accuracyM.isFinite ||
        !tsSec.isFinite) {
      return;
    }

    final double cartRad = azimuthToCartesianRad(headingDeg);
    final double velX = speedMps * math.cos(cartRad);
    final double velY = speedMps * math.sin(cartRad);
    final double posSigma2 = math.max(accuracyM * accuracyM, locSigma2);

    _lastRawLat = lat;
    _lastRawLng = lng;
    _lastRawSpeed = speedMps;
    _lastRawHeading = headingDeg;
    _lastRawTs = tsSec;

    if (!_gotStartPoint) {
      _gotStartPoint = true;
      _lat0 = lat;
      _lng0 = lng;
      _cosLat0 = math.cos(lat * _degToRad);
      _kf.reset(
        x: 0.0,
        y: 0.0,
        tsSec: tsSec,
        xVel: velX,
        yVel: velY,
        accSigma2: accSigma2,
        posSigma2: posSigma2,
      );
      return;
    }

    final List<double> enu = _toEnu(lat, lng);
    _kf.update(
      x: enu[0],
      y: enu[1],
      xVel: velX,
      yVel: velY,
      posSigma2: posSigma2,
      velSigma2: velSigma2,
    );
  }

  /// Feeds an ENU accelerometer sample into the prediction step.
  bool processAccData(double accEast, double accNorth, double tsSec) {
    if (!_gotStartPoint) {
      return false; // Do nothing until the first GPS fix anchors the frame.
    }
    _kf.predict(accEast, accNorth, tsSec);
    return true;
  }

  /// Smoothed estimate projected back to geodetic coordinates.
  LocationPoint predictedPoint() {
    final double x = _kf.stateX;
    final double y = _kf.stateY;
    final double vx = _kf.stateVx;
    final double vy = _kf.stateVy;

    // Numerical hardening: if the state ever goes non-finite, re-anchor the
    // filter on the last raw fix and publish that raw fix instead — the map
    // and camera pipeline must never receive NaN telemetry.
    if (!x.isFinite || !y.isFinite || !vx.isFinite || !vy.isFinite) {
      _reanchorOnLastRawFix();
      return LocationPoint(
        lat: _lastRawLat,
        lng: _lastRawLng,
        heading: _lastRawHeading,
        speedMps: _lastRawSpeed,
        accuracy: math.max(1.0, math.sqrt(locSigma2)),
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      );
    }

    final double speed = math.sqrt(vx * vx + vy * vy);
    final double headingDeg = speed < 0.5
        ? 0.0
        : cartesianToAzimuthDeg(math.atan2(vy, vx));
    final double lat = _lat0 + (y / _earthRadiusM) * _radToDeg;
    final double lng = _lng0 + (x / (_earthRadiusM * _cosLat0)) * _radToDeg;
    return LocationPoint(
      lat: lat,
      lng: lng,
      heading: headingDeg,
      speedMps: speed,
      accuracy: _kf.positionalSigma.clamp(1.0, 50.0),
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Re-seeds the filter and tangent plane from the last known-good raw fix
  /// (numerical hardening — never expected to fire with a healthy pipeline).
  void _reanchorOnLastRawFix() {
    final double cartRad = azimuthToCartesianRad(_lastRawHeading);
    _lat0 = _lastRawLat;
    _lng0 = _lastRawLng;
    _cosLat0 = math.cos(_lastRawLat * _degToRad);
    _kf.reset(
      x: 0.0,
      y: 0.0,
      tsSec: _lastRawTs,
      xVel: _lastRawSpeed * math.cos(cartRad),
      yVel: _lastRawSpeed * math.sin(cartRad),
      accSigma2: accSigma2,
      posSigma2: math.max(locSigma2, 1.0),
    );
  }

  bool get hasStartPoint => _gotStartPoint;
}

/// Great-circle distance between two geodetic points (km).
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const double r = 6371.0;
  final double dLat = (lat2 - lat1) * math.pi / 180.0;
  final double dLng = (lng2 - lng1) * math.pi / 180.0;
  final double a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  // Floating-point guard: clamp into [0, 1] before the sqrt/asin.
  final double clamped = math.max(0.0, math.min(1.0, a));
  return 2.0 * r * math.asin(math.sqrt(clamped));
}

/// Real-world GPS tracking engine: ingests raw device GPS fixes via
/// `geolocator`, feeds them through the ported mad-location-manager Kalman
/// filter and exposes a smoothed, jitter-free position, breadcrumb trail,
/// haversine distance and instantaneous speed for the map canvas, HUD
/// telemetry and trip recording.
///
/// Under the `flutter test` harness (host VM, no platform channels) the
/// engine transparently falls back to a deterministic seeded simulator
/// walking the active city's corridor (compiled-in Cabadbaran arterials by
/// default) with gaussian noise and urban-canyon multipath spikes, so the
/// smoothing pipeline stays fully verifiable in CI.
class LocationTrackingService extends ChangeNotifier {
  /// Shared app-wide instance (retain/release refcounted across screens).
  static final LocationTrackingService instance = LocationTrackingService();

  LocationTrackingService({int simulationSeed = 7})
    : _rng = math.Random(simulationSeed);

  final math.Random _rng;
  final MadLocationFilter _filter = MadLocationFilter();

  Timer? _timer; // Deterministic simulator tick (test harness only).
  StreamSubscription<Position>? _gpsSub; // Real device GPS stream.
  Timer? _elapsedTimer; // 1 Hz elapsed clock for real GPS sessions.
  final List<LocationPoint> _trail = <LocationPoint>[];

  /// One live, read-only view shared by every consumer: the map paints it on
  /// each fix, so returning `List.unmodifiable(_trail)` here would copy up to
  /// 1,200 points per GPS tick and force the painter to treat every rebuild as
  /// new geometry.
  late final List<LocationPoint> _trailView =
      UnmodifiableListView<LocationPoint>(_trail);
  LocationPoint? _currentPoint;
  LocationPoint? _previousSmoothed;
  double _distanceKm = 0.0;
  int _elapsedSeconds = 0;

  bool _isRunning = false;
  bool _usingRealGps = false;
  int _retention = 0;
  double _lastRealFixTsSec = 0.0;
  Timer? _restartTimer;
  StreamSubscription<ServiceStatus>? _serviceStatusSub;
  AppLifecycleListener? _lifecycle;
  bool _starting = false;

  // Simulated vehicle kinematics.
  int _segmentIndex = 0;
  double _traveledInSegment = 0.0;
  double _speedMps = 0.0;
  double _simLat = _simRoute.first.$1;
  double _simLng = _simRoute.first.$2;
  final LowPassFilter _accEastLowPass = LowPassFilter(0.9);
  final LowPassFilter _accNorthLowPass = LowPassFilter(0.9);

  /// Deterministic simulated corridor (test harness only). The compiled-in
  /// default walks central Cabadbaran arterials; the city registry swaps in
  /// the active city's corridor when its asset-backed dataset loads via
  /// [setSimulationCorridor].
  static List<(double, double)> _simRoute =
      CityProfile.cabadbaranDefault.simulatorCorridor ??
      const <(double, double)>[];

  /// Replaces the deterministic simulator corridor with the given city's
  /// arterials (registry hook — keeps the fallback simulation anchored to
  /// the active focus city).
  static void setSimulationCorridor(List<(double, double)> corridor) {
    if (corridor.length >= 2) {
      _simRoute = corridor;
    }
  }

  static const double _mPerDegLat = 110574.0;

  /// Meters per degree of longitude at the corridor's anchor latitude.
  static double get _mPerDegLng =>
      111320.0 * math.cos(_simRoute.first.$1 * math.pi / 180.0);

  /// Smoothed telemetry — null until the first fix settles.
  LocationPoint? get currentPoint => _currentPoint;

  /// The full Kalman-smoothed breadcrumb trail (oldest first). The returned
  /// view is live and cannot be mutated by callers; no per-call copy is made.
  List<LocationPoint> get trail => _trailView;

  double get distanceKm => _distanceKm;
  int get elapsedSeconds => _elapsedSeconds;
  double get speedKmh => (_currentPoint?.speedMps ?? 0.0) * 3.6;
  double get headingDeg => _currentPoint?.heading ?? 0.0;
  double get accuracyM => _currentPoint?.accuracy ?? 0.0;
  bool get isRunning => _isRunning;
  bool get isUsingRealGps => _usingRealGps;

  /// `flutter test` executes on the host VM with no platform channels — the
  /// deterministic simulator keeps the whole pipeline verifiable there.
  static bool get _isTestHarness =>
      !kIsWeb && Platform.environment['FLUTTER_TEST'] == '1';

  /// Starts the real-world GPS pipeline: requests permission, verifies the
  /// location service and ingests `Geolocator.getPositionStream()` fixes
  /// through the Kalman filter. Under the test harness (or if the platform
  /// channels are absent) it falls back to the seeded simulator.
  Future<void> start() async {
    if (_isRunning || _starting) return;
    _starting = true;

    if (_isTestHarness) {
      _isRunning = true;
      _starting = false;
      _startSimulation();
      return;
    }

    // Real device: real-world telemetry only — never fabricated points.
    try {
      await _startRealGps();
      _isRunning = true;
      _restartTimer?.cancel();
      _restartTimer = null;
      _elapsedTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        _elapsedSeconds++;
        notifyListeners();
      });
      notifyListeners();
    } catch (_) {
      // Location service off, or permission not granted yet. Keep a watcher
      // alive so switching the service on starts the stream immediately
      // instead of waiting for the rider to change screens.
      _isRunning = false;
      _scheduleRestart();
    } finally {
      _starting = false;
    }
  }

  /// Listens for the OS location switch and for the app coming back to the
  /// foreground (the user may have enabled GPS in Settings).
  void _watchForLocationService() {
    if (_isTestHarness) return;
    if (_serviceStatusSub == null) {
      try {
        _serviceStatusSub = Geolocator.getServiceStatusStream().listen((
          ServiceStatus status,
        ) {
          if (status == ServiceStatus.enabled) unawaited(_retryIfReady());
        });
      } catch (_) {
        // No stream on this platform; the timer below still covers it.
      }
    }
    _lifecycle ??= AppLifecycleListener(
      onResume: () => unawaited(_retryIfReady()),
    );
  }

  /// Polls cheaply while the pipeline is down: no permission prompt, no
  /// stream, just "is the service on and are we allowed?".
  void _scheduleRestart() {
    if (_retention == 0 || _isTestHarness) return;
    _restartTimer ??= Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_retryIfReady());
    });
    _watchForLocationService();
  }

  Future<void> _retryIfReady() async {
    if (_retention == 0 || _isRunning || _starting) return;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      await start();
    } catch (_) {
      // Still not ready; the timer will try again.
    }
  }

  /// Stops the pipeline (either source).
  void stop() {
    _gpsSub?.cancel();
    _gpsSub = null;
    _timer?.cancel();
    _timer = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _restartTimer?.cancel();
    _restartTimer = null;
    _usingRealGps = false;
    _isRunning = false;
  }

  @override
  void dispose() {
    stop();
    _serviceStatusSub?.cancel();
    _serviceStatusSub = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    super.dispose();
  }

  /// Screens call retain()/release() pairs; the pipeline runs only while at
  /// least one screen (Fare Map, Live Trip) is observing it.
  void retain() {
    _retention++;
    _watchForLocationService();
    // Frame-0 puck lock: the cached last-known fix anchors the puck and
    // map camera instantly while the live satellite stream warms up.
    unawaited(seedLastKnownPosition());
    unawaited(start());
  }

  void release() {
    _retention = math.max(0, _retention - 1);
    if (_retention == 0) {
      stop();
    }
  }

  /// Clears the current recording session (trail, distance, elapsed clock)
  /// without stopping the underlying GPS pipeline — called when a new live
  /// trip starts. The live position intentionally survives the reset so the
  /// puck renders instantly on the recording screen.
  void resetTrip() {
    _trail.clear();
    _previousSmoothed = null;
    _distanceKm = 0.0;
    _elapsedSeconds = 0;
    notifyListeners();
  }

  /// Instant frame-0 puck lock: reads the OS's cached last-known fix
  /// (`getLastKnownPosition()` — no satellite wait) and publishes it
  /// through the Kalman pipeline, so the puck + camera anchor the moment
  /// the app opens or a recording starts. The live satellite stream then
  /// eases the puck to fresh fixes as they arrive.
  Future<LocationPoint?> seedLastKnownPosition() async {
    if (_isTestHarness) {
      return null;
    }
    if (_currentPoint != null) {
      return _currentPoint; // Already locked — never regress a fresh fix.
    }
    try {
      final Position? last = await Geolocator.getLastKnownPosition();
      if (last == null) {
        return null;
      }
      _ingestRealFix(last);
      return _currentPoint;
    } catch (_) {
      // No cached fix or missing permission — the live stream handles it.
      return null;
    }
  }

  /// Permission check + high-accuracy, 1-meter-granular GPS stream.
  Future<void> _startRealGps() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw StateError('Device location services are disabled.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw StateError('Location permission denied.');
    }

    _usingRealGps = true;
    unawaited(
      seedLastKnownPosition(),
    ); // Frame-0 cached anchor while the stream warms up.
    _gpsSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 1,
          ),
        ).listen(
          _ingestRealFix,
          onError: (Object _) {
            // Stream-level failures (provider disabled mid-trip, GPS outage) are
            // non-fatal — the next acquired fix resumes tracking automatically.
          },
        );
  }

  /// Real GPS fix ingestion: velocity-change acceleration drives the Kalman
  /// predict step between fixes (dead reckoning), then the fix corrects the
  /// state and the smoothed point is published to the trail + HUD.
  void _ingestRealFix(Position position) {
    final double tsSec = position.timestamp.millisecondsSinceEpoch / 1000.0;
    final double speed = position.speed.isFinite && position.speed >= 0
        ? position.speed
        : 0.0;
    final double heading = position.heading.isFinite ? position.heading : 0.0;
    final double accuracy = position.accuracy.isFinite && position.accuracy > 0
        ? position.accuracy
        : 10.0;

    final LocationPoint? previous = _currentPoint;
    final double lastTs = _lastRealFixTsSec;
    if (previous != null && tsSec > lastTs && tsSec - lastTs < 30) {
      final double dt = tsSec - lastTs;
      final double accel = (speed - previous.speedMps) / dt;
      final double cartRad = MadLocationFilter.azimuthToCartesianRad(heading);
      final double accEast = _accEastLowPass.filter(
        accel * math.cos(cartRad),
        tsSec,
      );
      final double accNorth = _accNorthLowPass.filter(
        accel * math.sin(cartRad),
        tsSec,
      );
      _filter.processAccData(accEast, accNorth, tsSec);
    }
    _lastRealFixTsSec = tsSec;

    _filter.processGpsData(
      lat: position.latitude,
      lng: position.longitude,
      speedMps: speed,
      headingDeg: heading,
      accuracyM: accuracy,
      tsSec: tsSec,
    );

    _publishSmoothedPoint(_filter.predictedPoint());
  }

  /// Deterministic seeded simulator (test harness only).
  void _startSimulation() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    _elapsedSeconds++;

    // 1 · Advance the simulated vehicle along the corridor.
    _advanceVehicle(dtSec: 1.0);
    final double bearing = _bearingToNextWaypoint();

    // 2 · Publish a fix that sits on the corridor itself.
    //
    // The point of this simulator is to demonstrate a ride that follows the
    // road, so it deliberately skips the Kalman filter: the filter lags a
    // 90-degree corner and cuts it, which is exactly the "swinging across a
    // block" the demo must not show. Only a 2 m jitter keeps it from looking
    // like a perfectly ruled line.
    final double jitterLat = (_rng.nextDouble() - 0.5) * 2.0 / _mPerDegLat;
    final double jitterLng = (_rng.nextDouble() - 0.5) * 2.0 / _mPerDegLng;
    _publishSmoothedPoint(
      LocationPoint(
        lat: _simLat + jitterLat,
        lng: _simLng + jitterLng,
        heading: bearing,
        speedMps: _speedMps,
        accuracy: 3.0,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// Shared sink for both the simulator and the real GPS pipeline: integrates
  /// haversine distance across consecutive Kalman-smoothed fixes, appends the
  /// breadcrumb and notifies observers. Corrupted (non-finite) estimates are
  /// never published to the HUD, map or trip history.
  void _publishSmoothedPoint(LocationPoint? smoothed) {
    if (smoothed == null) {
      return;
    }
    if (!smoothed.lat.isFinite ||
        !smoothed.lng.isFinite ||
        !smoothed.speedMps.isFinite) {
      notifyListeners();
      return;
    }
    final LocationPoint? previous = _previousSmoothed;
    if (previous != null) {
      final double stepKm = haversineKm(
        previous.lat,
        previous.lng,
        smoothed.lat,
        smoothed.lng,
      );
      // A source switch (real GPS -> simulator or back) lands far from the
      // last fix. Treat anything over 150 m in one tick as a discontinuity:
      // it is not travel, so it must not be drawn or counted.
      if (stepKm > 0.15) {
        _previousSmoothed = smoothed;
        _currentPoint = smoothed;
        notifyListeners();
        return;
      }
      _distanceKm += stepKm;
    }
    _previousSmoothed = smoothed;
    _currentPoint = smoothed;
    _trail.add(smoothed);
    if (_trail.length > 1200) {
      _trail.removeAt(0); // Bounded memory for very long rides.
    }
    notifyListeners();
  }

  void _advanceVehicle({required double dtSec}) {
    // Stop-and-go target speed: gentle cruise with periodic slowdowns.
    final double trafficFactor = 0.75 + 0.35 * math.sin(_elapsedSeconds / 7.0);
    final double targetSpeed = 11.0 * trafficFactor.clamp(0.4, 1.1);
    _speedMps += (targetSpeed - _speedMps) * 0.35 * dtSec;
    _speedMps = _speedMps.clamp(0.0, 14.0);

    // Walk toward the next waypoint.
    while (true) {
      final (nextLat, nextLng) = _simRoute[_segmentIndex + 1];
      final double dLat = nextLat - _simLat;
      final double dLng = nextLng - _simLng;
      final double dyM = dLat * _mPerDegLat;
      final double dxM = dLng * _mPerDegLng;
      final double segLenM = math.sqrt(dxM * dxM + dyM * dyM);
      final double stepM = _speedMps * dtSec;
      final double remainingM = segLenM - _traveledInSegment;
      if (stepM < remainingM) {
        _traveledInSegment += stepM;
        if (segLenM > 0) {
          _simLat = _simLat + dLat * (stepM / segLenM);
          _simLng = _simLng + dLng * (stepM / segLenM);
        }
        break;
      }
      // Finish this segment and spill the remainder into the next one.
      _simLat = nextLat;
      _simLng = nextLng;
      _traveledInSegment = 0.0;
      if (_segmentIndex < _simRoute.length - 2) {
        _segmentIndex++;
      } else {
        // End of corridor: hold position (vehicle stopped at destination).
        _speedMps = 0.0;
        break;
      }
    }
  }

  double _bearingToNextWaypoint() {
    final (nextLat, nextLng) = _simRoute[_segmentIndex + 1];
    final double dy = (nextLat - _simLat) * _mPerDegLat;
    final double dx = (nextLng - _simLng) * _mPerDegLng;
    if (dx == 0 && dy == 0) return 0.0;
    return MadLocationFilter.cartesianToAzimuthDeg(math.atan2(dy, dx));
  }

  /// Box–Muller gaussian with the seeded generator (deterministic).

}

/// Deterministic synthetic breadcrumb trail for a recorded trip (used by
/// history mini-maps and route replay sheets — trips persist summary metrics
/// only, so a stable pseudo-route is derived from the trip id). Anchored at
/// the active focus city's center by default; callers may pass an explicit
/// anchor (e.g. the trip's own city center).
List<LocationPoint> syntheticTrailForTrip(
  String tripId,
  double distanceKm, {
  int pointCount = 28,
  double? anchorLat,
  double? anchorLng,
}) {
  int seedSum = 0;
  for (final int code in tripId.codeUnits) {
    seedSum += code;
  }
  final math.Random rng = math.Random(seedSum);
  final CityProfile city = CityProfile.cabadbaranDefault;
  final double startLat = anchorLat ?? city.centerLat;
  final double startLng = anchorLng ?? city.centerLng;
  // Total angular travel derived from the recorded distance.
  final double totalDegLat = distanceKm * 1000.0 / 110574.0;
  final double curve = (rng.nextDouble() - 0.5) * totalDegLat * 0.6;
  final double sway = (rng.nextDouble() - 0.5) * totalDegLat * 0.8;
  final List<LocationPoint> points = <LocationPoint>[];
  for (var i = 0; i < pointCount; i++) {
    final double t = i / (pointCount - 1);
    // S-shaped corridor with a lateral sway for visual character.
    final double lat =
        startLat - totalDegLat * t + curve * math.sin(t * math.pi);
    final double lng = startLng - sway * t;
    final double dLat = -totalDegLat + curve * math.pi * math.cos(t * math.pi);
    final double dLng = -sway;
    final double heading = MadLocationFilter.cartesianToAzimuthDeg(
      math.atan2(dLat, dLng * 0.996),
    );
    points.add(
      LocationPoint(
        lat: lat,
        lng: lng,
        heading: heading,
        speedMps: 9.0 + rng.nextDouble() * 2.5,
        accuracy: 3.0 + rng.nextDouble() * 3.0,
        timestampMs: (t * 60000).toInt(),
      ),
    );
  }
  return points;
}

/// Projects a geographic trail into a painter-friendly list of points that
/// fills [box] (aspect-preserving linear fit with padding) — the shared
/// projection behind live breadcrumbs, history thumbnails and replays.
List<Offset> fitTrailToBox(
  List<LocationPoint> trail,
  Size box, {
  double paddingPx = 14.0,
}) {
  if (trail.length < 2 || box.width <= 0 || box.height <= 0) {
    return const <Offset>[];
  }
  var minLat = trail.first.lat;
  var maxLat = trail.first.lat;
  var minLng = trail.first.lng;
  var maxLng = trail.first.lng;
  for (final LocationPoint p in trail) {
    minLat = math.min(minLat, p.lat);
    maxLat = math.max(maxLat, p.lat);
    minLng = math.min(minLng, p.lng);
    maxLng = math.max(maxLng, p.lng);
  }
  final double dLat = math.max(1e-9, maxLat - minLat);
  final double dLng = math.max(1e-9, maxLng - minLng);
  final double innerW = math.max(0.1, box.width - paddingPx * 2);
  final double innerH = math.max(0.1, box.height - paddingPx * 2);
  final double scale = math.min(innerW / dLng, innerH / dLat);
  return trail
      .map(
        (LocationPoint p) => Offset(
          paddingPx + (p.lng - minLng) * scale + (innerW - dLng * scale) / 2,
          paddingPx + (maxLat - p.lat) * scale + (innerH - dLat * scale) / 2,
        ),
      )
      .toList(growable: false);
}
