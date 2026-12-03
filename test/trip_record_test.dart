import 'package:farefair/models/trip_record.dart';
import 'package:farefair/models/vehicle_type.dart';
import 'package:farefair/services/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('composed evidence survives persistence and the sync wire', () {
    final TripRecord trip = TripRecord(
      id: 'trip-composed-1',
      vehicle: VehicleInfo.getById('tricycle'),
      origin: 'Bugho, Bay-Ang',
      destination: 'Bung-Aw, Bay-Ang',
      distanceKm: 4.2,
      durationSeconds: 660,
      passengerCount: 1,
      isPakyaw: false,
      isDiscounted: false,
      minCalculatedFare: 80,
      maxCalculatedFare: 80,
      timestamp: DateTime.utc(2026, 11, 29, 7, 15),
      city: 'Cabadbaran City',
      fareBasis: 'CTFRB 24 Sep 2026',
      fareRows: const <int>[6, 7],
      isComposed: true,
    );

    final TripRecord restored = TripRecord.fromJson(trip.toJson());
    expect(restored.isComposed, isTrue);
    expect(restored.fareRows, <int>[6, 7]);
    expect(restored.fareBasis, 'CTFRB 24 Sep 2026');

    final Map<String, Object?> wire = tripToSyncJson(trip);
    expect(wire['isComposed'], isTrue);
    expect(wire['fareRows'], <int>[6, 7]);
    expect(wire['fareBasis'], 'CTFRB 24 Sep 2026');
    expect(wire['instrumentId'], 'cabadbaran-board-matrix-2026-09-24');
  });

  test('fromJson accepts the wire shape an older build left on disk', () {
    final TripRecord trip = TripRecord.fromJson(<String, Object?>{
      'clientTripId': 'trip-1796220785390',
      'origin': 'Poblacion 1, Cabadbaran City',
      'destination': 'Bayabas, Cabadbaran City',
      'distanceKm': 3.0,
      'durationSeconds': 600,
      'passengers': 2,
      'isPakyaw': false,
      'discounted': true,
      'fareMin': 50,
      'fareMax': 50,
      'fareBasis': 'CTFRB 24 Sep 2026',
      'fareRows': <int>[4],
      'isComposed': false,
      'recordedAt': '2026-12-03T00:00:00.000Z',
      'points': <List<Object?>>[
        <Object?>[9.1, 125.5, 1000],
        <Object?>[9.2, 125.6, 2000],
      ],
    });

    expect(trip.id, 'trip-1796220785390');
    expect(trip.passengerCount, 2);
    expect(trip.isDiscounted, isTrue);
    expect(trip.minCalculatedFare, 50);
    expect(trip.timestamp.toUtc().year, 2026);
    expect(trip.routePoints.length, 2);
    expect(trip.routePoints.first.recordedAtMs, 1000);
  });
}
