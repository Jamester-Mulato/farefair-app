import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:farefair/services/location_tracking_service.dart';

void main() {
  test('diagnostic: kalman pipeline stays finite across 180 simulated ticks',
      () async {
    late List<LocationPoint> trail;
    late double distanceKm;
    late LocationPoint? current;

    FakeAsync().run((async) {
      final service = LocationTrackingService();
      service.start();
      async.elapse(const Duration(seconds: 180));
      trail = service.trail;
      distanceKm = service.distanceKm;
      current = service.currentPoint;
      service.dispose();
    });

    // ignore: avoid_print
    print('DIAG_TICKS=${trail.length}');
    // ignore: avoid_print
    print('DIAG_DISTANCE_KM=$distanceKm');
    // ignore: avoid_print
    print(
        'DIAG_LAST lat=${current?.lat} lng=${current?.lng} heading=${current?.heading} speed=${current?.speedMps} accuracy=${current?.accuracy}');

    // Log the first bad point if any.
    for (var i = 0; i < trail.length; i++) {
      final p = trail[i];
      final ok = p.lat.isFinite &&
          p.lng.isFinite &&
          p.heading.isFinite &&
          p.speedMps.isFinite &&
          p.accuracy.isFinite;
      if (!ok) {
        // ignore: avoid_print
        print(
            'DIAG_BAD_POINT index=$i lat=${p.lat} lng=${p.lng} heading=${p.heading} speed=${p.speedMps} accuracy=${p.accuracy}');
        break;
      }
    }

    for (final p in trail) {
      expect(p.lat.isFinite, isTrue,
          reason: 'lat must stay finite (got ${p.lat})');
      expect(p.lng.isFinite, isTrue);
      expect(p.heading.isFinite, isTrue);
      expect(p.speedMps.isFinite, isTrue);
      expect(p.accuracy.isFinite, isTrue);
    }
    expect(distanceKm.isFinite, isTrue);
  });
}
