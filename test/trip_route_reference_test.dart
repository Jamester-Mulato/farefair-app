import 'dart:convert';

import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/trip_route_reference.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const VehicleInfo _tricycle = VehicleInfo(
  category: VehicleCategory.tricycle,
  id: 'tricycle',
  name: 'Tricycle',
  tag: 'Motorized',
  description: 'Test vehicle',
  icon: Icons.electric_rickshaw,
  baseFare: 15,
  baseDistanceKm: 1,
  perKmRate: 2.5,
  minFare: 12,
  maxCustomary: 65,
  typicalCapacity: 4,
  regulationMatrix: 'Test matrix',
);

const List<RoutePoint> _trail = <RoutePoint>[
  RoutePoint(8.9836, 125.5344, recordedAtMs: 0),
  RoutePoint(8.9930, 125.5320, recordedAtMs: 180000),
  RoutePoint(9.0030, 125.5300, recordedAtMs: 360000),
  RoutePoint(9.0130, 125.5270, recordedAtMs: 480000),
  RoutePoint(9.0200, 125.5250, recordedAtMs: 540000),
];

TripRecord _trip({double distanceKm = 5.81, List<RoutePoint> trail = _trail}) =>
    TripRecord(
      id: 'trip-route-1',
      vehicle: _tricycle,
      origin: 'Poblacion',
      destination: 'Bugho, Bay-Ang',
      distanceKm: distanceKm,
      durationSeconds: 540,
      passengerCount: 1,
      isPakyaw: false,
      isDiscounted: false,
      minCalculatedFare: 40,
      maxCalculatedFare: 40,
      timestamp: DateTime.utc(2026, 11, 2, 8),
      city: 'Cabadbaran City',
      fareBasis: 'S.C.O. 2020-012',
      fareRows: const <int>[6],
      routePoints: trail,
    );

/// A trimmed but structurally faithful Directions response.
String _directions({
  double distance = 6850,
  double duration = 1080,
  List<List<double>> coordinates = const <List<double>>[
    <double>[125.5344, 8.9836],
    <double>[125.5320, 8.9930],
    <double>[125.5300, 9.0030],
    <double>[125.5270, 9.0130],
    <double>[125.5250, 9.0200],
  ],
}) => jsonEncode(<String, Object?>{
  'routes': <Object?>[
    <String, Object?>{
      'distance': distance,
      'duration': duration,
      'geometry': <String, Object?>{
        'type': 'LineString',
        'coordinates': coordinates,
      },
    },
  ],
});

/// Two alternatives: the fastest is longer, the other is the shorter path.
String _directionsWithAlternatives() => jsonEncode(<String, Object?>{
  'routes': <Object?>[
    <String, Object?>{
      'distance': 9000,
      'duration': 900,
      'geometry': <String, Object?>{
        'type': 'LineString',
        'coordinates': const <List<double>>[
          <double>[125.5344, 8.9836],
          <double>[125.5250, 9.0200],
        ],
      },
    },
    <String, Object?>{
      'distance': 6850,
      'duration': 1080,
      'geometry': <String, Object?>{
        'type': 'LineString',
        'coordinates': const <List<double>>[
          <double>[125.5344, 8.9836],
          <double>[125.5250, 9.0200],
        ],
      },
    },
  ],
});

void main() {
  group('parseDirections', () {
    test('reads distance, duration and geometry', () {
      final RouteReference? route = parseDirections(_directions());

      expect(route, isNotNull);
      expect(route!.distanceKm, closeTo(6.85, 0.001));
      expect(route.durationMinutes, closeTo(18, 0.001));
      expect(route.points.length, 5);
      expect(route.points.first.lat, closeTo(8.9836, 1e-6));
      expect(route.points.first.lng, closeTo(125.5344, 1e-6));
      expect(route.source, contains('Mapbox'));
    });

    test('refuses a body with no routes', () {
      expect(parseDirections('{"routes":[]}'), isNull);
    });

    test('refuses a body that is not JSON', () {
      expect(parseDirections('<html>'), isNull);
      expect(parseDirections(null), isNull);
      expect(parseDirections('  '), isNull);
    });

    test('refuses a route without usable geometry', () {
      expect(
        parseDirections(_directions(coordinates: const <List<double>>[])),
        isNull,
      );
    });

    test('refuses a zero-length route', () {
      expect(parseDirections(_directions(distance: 0)), isNull);
    });

    test('keeps the shortest of the returned alternatives', () {
      final RouteReference? route = parseDirections(
        _directionsWithAlternatives(),
      );

      expect(route, isNotNull);
      expect(route!.distanceKm, closeTo(6.85, 0.001));
      expect(route.source, contains('shortest of 2 alternatives'));
    });
  });

  group('referenceRouteBetween', () {
    test('builds a driving request for the two breadcrumbs', () async {
      Uri? seen;
      final RouteReference? route = await referenceRouteBetween(
        _trail.first,
        _trail.last,
        token: 'pk.test',
        fetch: (Uri uri) async {
          seen = uri;
          return _directions();
        },
      );

      expect(route, isNotNull);
      expect(seen!.host, 'api.mapbox.com');
      expect(seen!.path, contains('/directions/v5/mapbox/driving/'));
      expect(seen!.path, contains('125.5344,8.9836'));
      expect(seen!.path, contains('125.525,9.02'));
      expect(seen!.queryParameters['geometries'], 'geojson');
      expect(seen!.queryParameters['alternatives'], 'true');
      expect(seen!.queryParameters['access_token'], 'pk.test');
    });

    test('returns null instead of throwing when the fetch fails', () async {
      final RouteReference? route = await referenceRouteBetween(
        _trail.first,
        _trail.last,
        fetch: (Uri uri) async => null,
      );
      expect(route, isNull);
    });

    test('returns null when the fetcher throws', () async {
      final RouteReference? route = await referenceRouteBetween(
        _trail.first,
        _trail.last,
        fetch: (Uri uri) async => throw const SocketExceptionStub(),
      );
      expect(route, isNull);
    });

    test('returns null for coordinates that are not finite', () async {
      final RouteReference? route = await referenceRouteBetween(
        const RoutePoint(double.nan, 125.0),
        _trail.last,
        fetch: (Uri uri) async => _directions(),
      );
      expect(route, isNull);
    });
  });

  group('compareRoute', () {
    RouteReference reference(double km) => RouteReference(
      points: _trail,
      distanceKm: km,
      durationMinutes: 10,
      source: 'test',
    );

    test('a ride within 10% of the road route matches it', () {
      final RouteComparison c = compareRoute(
        trip: _trip(distanceKm: 6.0),
        reference: reference(5.81),
      );
      expect(c.match, RouteMatch.matches);
      expect(c.extraKm, closeTo(0.19, 0.001));
      expect(c.deviationKm, closeTo(0, 0.001));
    });

    test('a ride up to 35% longer is reported as longer', () {
      final RouteComparison c = compareRoute(
        trip: _trip(distanceKm: 7.0),
        reference: reference(5.81),
      );
      expect(c.match, RouteMatch.longer);
    });

    test('a ride over 35% longer is reported as much longer', () {
      final RouteComparison c = compareRoute(
        trip: _trip(distanceKm: 9.0),
        reference: reference(5.81),
      );
      expect(c.match, RouteMatch.muchLonger);
    });

    test('a trail shorter than the road route is not treated as a shortcut', () {
      final RouteComparison c = compareRoute(
        trip: _trip(distanceKm: 3.0),
        reference: reference(5.81),
      );
      expect(c.match, RouteMatch.shorter);
      expect(c.match.note, contains('part of the ride may not have been'));
    });

    test('without a reference route the comparison is unknown', () {
      final RouteComparison c = compareRoute(
        trip: _trip(),
        reference: null,
      );
      expect(c.match, RouteMatch.unknown);
      expect(c.hasReference, isFalse);
      expect(c.extraKm, isNull);
      expect(c.straightKm, greaterThan(0));
    });

    test('a trail that leaves the road route shows a deviation', () {
      final RouteReference straight = RouteReference(
        points: const <RoutePoint>[
          RoutePoint(8.9836, 125.5344),
          RoutePoint(9.0200, 125.5250),
        ],
        distanceKm: 5.81,
        durationMinutes: 10,
        source: 'test',
      );
      final RouteComparison c = compareRoute(
        trip: _trip(),
        reference: straight,
      );
      expect(c.deviationKm, greaterThan(0));
    });

    test('measures the worst excursion, its place and the on-road share', () {
      final RouteComparison c = compareRoute(
        trip: _trip(
          trail: const <RoutePoint>[
            RoutePoint(8.9836, 125.5344),
            RoutePoint(9.0000, 125.5000),
            RoutePoint(9.0200, 125.5250),
          ],
        ),
        reference: reference(5.81),
      );

      expect(c.maxDeviationKm, greaterThan(0.5));
      expect(c.deviationAtFraction, closeTo(0.5, 0.01));
      expect(c.onRouteShare, lessThan(1));
      expect(c.startGapKm, closeTo(0, 0.001));
      expect(c.endGapKm, closeTo(0, 0.001));
      expect(c.trailMinutes, closeTo(9, 0.001));
      expect(c.reading, contains('at its farthest'));
    });
  });
}

/// A stand-in for a transport failure; the service swallows any exception.
class SocketExceptionStub implements Exception {
  const SocketExceptionStub();
}
