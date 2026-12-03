import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:farefair/main.dart';
import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/screens/fare_result_screen.dart';
import 'package:farefair/screens/live_trip_recording_screen.dart';
import 'package:farefair/screens/passenger_details_screen.dart';
import 'package:farefair/state/trip_state.dart';

/// Zero-overflow adaptive fluidity guards.
///
/// The Universal Zero-Overflow mandate requires every screen to survive the
/// most constrained viewport (320px logical width) under extreme
/// accessibility font scaling (TextScale >= 1.5x). Any RenderFlex overflow,
/// duplicate key collision or unbounded height exception reported during
/// these pumps fails the test.
void main() {
  testWidgets(
    'app shell renders overflow-free at 320px width and 1.6x text scale',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(const FareFairApp());

      // Fare Map tab (map canvas, estimator sheet, quick mode cards).
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Local offline ML estimator'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Vehicles tab (3-column vehicle grid).
      await tester.tap(find.text('Vehicles'));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Select vehicle type'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Ordinances tab (filter carousel + accordion cards).
      await tester.tap(find.text('Ordinances'));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Fare Reference'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // History tab (glass summary deck + meta chip wrap).
      await tester.tap(find.text('History'));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Trip History'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Scroll-controlled city selector bottom sheet.
      // Let the AnimatedSwitcher tab transition fully settle first so the
      // outgoing screen (which also carries a city-selector tune action in
      // its app bar) is disposed and the tune icon finder stays unambiguous.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Select Agusan del Norte City'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Select the city row and let the sheet dismiss cleanly. The sheet
      // scrolls as a whole now, so a long label never overflows the tiny
      // 320px viewport under 1.6x text scaling.
      final cityTile = find.text('Cabadbaran City, Caraga');
      await tester.scrollUntilVisible(
        cityTile,
        120.0,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(cityTile, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep flow screens render overflow-free at 320px width and 1.6x text scale',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final tripState = TripState();

      final sampleTrip = TripRecord(
        id: 'overflow-guard-trip',
        vehicle: VehicleInfo.getById('modern-puj'),
        origin: 'Butuan City Hall',
        destination: 'Langihan Bus Terminal',
        distanceKm: 12.6,
        durationSeconds: 22 * 60 + 10,
        passengerCount: 4,
        isPakyaw: true,
        isDiscounted: true,
        minCalculatedFare: 45.0,
        maxCalculatedFare: 1250.0,
        timestamp: DateTime(2026, 1, 1),
        city: 'Butuan City',
      );

      final screens = <Widget>[
        PassengerDetailsScreen(tripState: tripState),
        LiveTripRecordingScreen(tripState: tripState),
        FareResultScreen(tripState: tripState, tripRecord: sampleTrip),
      ];

      for (final screen in screens) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
