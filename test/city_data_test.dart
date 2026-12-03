import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:farefair/models/city_profile.dart';
import 'package:farefair/services/city_registry.dart';
import 'package:farefair/services/survey_mode.dart';
import 'package:farefair/state/trip_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CityProfile model', () {
    test('parses the bundled Cabadbaran schema', () async {
      final raw = await rootBundle.loadString(
        'assets/data/cities/cabadbaran.json',
      );
      final profile = CityProfile.fromJson(
        (jsonDecode(raw) as Map).cast<String, Object?>(),
      );

      expect(profile.id, 'cabadbaran');
      expect(profile.displayName, 'Cabadbaran City, Caraga');
      expect(profile.province, 'Agusan del Norte');
      // Tricycle-only app: one vehicle profile, the tricycle, active.
      expect(profile.vehicles.length, 1);
      expect(profile.vehicles.single.vehicleId, 'tricycle');
      expect(profile.vehicles.single.active, isTrue);
      expect(profile.fareFor('tricycle')!.minFare, 9.0);
    });

    test('app_config declares Cabadbaran only', () async {
      final raw = await rootBundle.loadString(CityRegistry.configAssetPath);
      final config = (jsonDecode(raw) as Map).cast<String, Object?>();

      expect(config['activeCityId'], 'cabadbaran');
      expect(config['province'], 'Agusan del Norte');

      final cities = config['cities'] as List<dynamic>;
      expect(cities.length, 1);
      expect((cities.single as Map)['id'], 'cabadbaran');
    });
  });

  group('CityRegistry', () {
    test('exposes the active focus city synchronously', () {
      expect(CityRegistry.instance.activeProfile.id, 'cabadbaran');
      expect(
        CityRegistry.instance.activeProfile.displayName,
        'Cabadbaran City, Caraga',
      );
      expect(CityRegistry.instance.activeProfile.demoRoute.distanceKm, 2.4);
    });

    test('the catalog holds Cabadbaran and nothing else', () {
      final names = CityRegistry.instance.allCities
          .map((city) => city.displayName)
          .toList();
      expect(names, <String>['Cabadbaran City, Caraga']);
      expect(
        CityRegistry.instance.profileByDisplayName('Butuan City, Caraga'),
        isNull,
      );
      expect(CityRegistry.instance.profileById('cabadbaran')!.status, 'active');
    });
  });

  group('TripState policy-driven fare math', () {
    tearDown(() => SurveyModeStore.mode.value = SurveyMode.lgu);

    test('LGU tricycle fare uses the posted flat rate', () {
      SurveyModeStore.mode.value = SurveyMode.lgu;
      final state = TripState();
      state.selectVehicle(state.vehicleWithCityFares('tricycle'));

      // SCO 2020-012 is a closed table: P9.00 flat, then the statutory 20%
      // discount. Distance adds nothing because there is no per-km column.
      final range = state.calculateFareRange(6.0);
      expect(range['exact'], closeTo(7.2, 0.001));
      expect(range['min'], 9.0); // floor at the published minimum
      expect(range['max'], 14.0); // min + 5, as the engine and SQL both do
    });

    test('Commuter tricycle fare uses the 24 Sep 2026 matrix', () {
      final state = TripState();
      SurveyModeStore.mode.value = SurveyMode.driver;
      state.selectVehicle(state.vehicleWithCityFares('tricycle'));

      // P13.00 minimum, +P2.00 for each km beyond the first, then the matrix's
      // printed 15.38% discount (not the statute's 20%).
      final range = state.calculateFareRange(6.0);
      expect(range['exact'], closeTo(19.46, 0.01)); // (13 + 5*2) * 0.8462
      expect(range['min'], 19.0);
      expect(range['max'], 24.0);
    });

    test('the app offers the tricycle only', () {
      final state = TripState();
      expect(
        state.cityVehicles.map((vehicle) => vehicle.id).toList(),
        <String>['tricycle'],
      );
      expect(state.isVehicleInScope('jeepney'), isFalse);
      expect(state.isVehicleInScope('habal-habal'), isFalse);
    });

    test('passenger bounds come from the city fare policy', () {
      final state = TripState();
      state.setPassengerCount(7); // above max -> ignored
      expect(state.passengerCount, 1);
      state.setPassengerCount(4); // tricycle capacity in the posted profile
      expect(state.passengerCount, 4);
      state.setPassengerCount(5); // above the new max -> ignored
      expect(state.passengerCount, 4);
    });

    test('fares are always per passenger, with no pakyaw multiplier', () {
      final state = TripState();
      state.selectVehicle(state.vehicleWithCityFares('tricycle'));
      state.toggleDiscount(false);
      state.setPassengerCount(3);
      final range = state.calculateFareRange(1.0);
      expect(range['exact'], closeTo(27.0, 0.01)); // P9.00 x 3 heads
    });
  });
}
