import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../platform/admin_platform.dart';
import 'admin_models.dart';

class AdminDataSource {
  const AdminDataSource._();

  /// Reads the datasets the Flutter app already bundles. There is no network
  /// fetch and no snapshot fallback: these assets are compiled into the build.
  static Future<AdminData> load() async {
    final Map<String, dynamic> config;
    try {
      config = asMap(jsonDecode(await rootBundle.loadString('assets/data/app_config.json')));
    } catch (error) {
      throw StateError('Could not read assets/data/app_config.json ($error)');
    }

    final cities = <String, CityDataset>{};
    final entries = asList(config['cities']);
    for (final entry in entries) {
      final asset = asString(asMap(entry)['asset']);
      if (asset.isEmpty) continue;
      try {
        final city = CityDataset.fromJson(asMap(jsonDecode(await rootBundle.loadString(asset))));
        if (city.id.isNotEmpty) cities[city.id] = city;
      } catch (error) {
        throw StateError('Could not read $asset ($error)');
      }
    }
    if (cities.isEmpty) {
      throw StateError('No city datasets were found in assets/data/cities/');
    }

    final active = asString(config['activeCityId']);
    return AdminData(
      cities: cities,
      activeCityId: cities.containsKey(active) ? active : cities.keys.first,
      source: const SourceInfo(kind: 'assets', base: 'assets/data/'),
    );
  }
}

class AdminFormat {
  const AdminFormat._();

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const List<String> _weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String weekday(DateTime date) => _weekdays[date.weekday - 1];

  static String _group(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i += 1) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String number(num value, [int decimals = 0]) {
    if (value.isNaN || value.isInfinite) return '—';
    final fixed = value.abs().toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final whole = _group(parts[0]);
    final sign = value < 0 ? '-' : '';
    return decimals > 0 && parts.length > 1 ? '$sign$whole.${parts[1]}' : '$sign$whole';
  }

  static String peso(num value, [int decimals = 0]) {
    if (value.isNaN || value.isInfinite) return '₱—';
    return '₱${number(value, decimals)}';
  }

  static String km(num value) {
    if (value.isNaN || value.isInfinite) return '—';
    return '${number(value, value < 10 ? 1 : 0)} km';
  }

  static String percent(num value, [int decimals = 0]) {
    if (value.isNaN || value.isInfinite) return '—';
    return '${number(value * 100, decimals)}%';
  }

  static String date(DateTime? value) {
    if (value == null) return '—';
    return '${_months[value.month - 1]} ${value.day}, ${value.year}';
  }

  static String time(DateTime? value, {bool withSeconds = false}) {
    if (value == null) return '—';
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final suffix = value.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  static String dateTime(DateTime? value) {
    if (value == null) return '—';
    return '${date(value)} · ${time(value)}';
  }

  static String relative(DateTime? value, {DateTime? now}) {
    if (value == null) return '—';
    final at = now ?? DateTime.now();
    final diff = at.difference(value);
    final minutes = diff.inMinutes < 0 ? 0 : diff.inMinutes;
    if (minutes < 1) return 'just now';
    if (minutes < 60) return '${minutes}m ago';
    final hours = minutes ~/ 60;
    if (hours < 24) return '${hours}h ago';
    final days = hours ~/ 24;
    if (days == 1) return 'yesterday';
    if (days < 7) return '${days}d ago';
    return date(value);
  }

  /// Stable yyyy-MM-dd key used for grouping and CSV filenames.
  static String dateKey(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  static DateTime startOfDay(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String truncate(String text, int limit) =>
      text.length > limit ? '${text.substring(0, limit - 1)}…' : text;
}

/// Deterministic Mulberry32 PRNG, bit-compatible with the JS implementation
/// used by the standalone console so the demo dataset matches it.
class Mulberry32 {
  Mulberry32(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;

  double next() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    final first = _imul(_state ^ (_state >>> 15), 1 | _state);
    final second = _imul(first ^ (first >>> 7), 61 | first);
    final t = ((first + second) & 0xFFFFFFFF) ^ first;
    final mixed = (t ^ (t >>> 14)) & 0xFFFFFFFF;
    return mixed / 4294967296.0;
  }
}

class AdminTrips {
  const AdminTrips._();

  static const List<String> _origins = <String>[
    'City Hall', 'Public Market', 'Integrated Terminal', 'Barangay Hall', 'Plaza',
    'District Hospital', 'State University', 'Port Area', 'Commercial Center',
  ];
  static const List<String> _destinations = <String>[
    'Poblacion', 'Barangay San Jose', 'Barangay Mabini', 'Barangay Rizal',
    'Barangay Bonifacio', 'Barangay Luna', 'Barangay Del Pilar', 'Upland Village',
    'Farm-to-Market Road',
  ];
  static const List<String> _flagReasons = <String>[
    'Reported fare above customary ceiling',
    'GPS breadcrumb gap over 400 m',
    'Passenger count exceeds seat cap',
    'Duplicate trip signature detected',
  ];

  static T _pick<T>(Mulberry32 random, List<T> list) =>
      list[(random.next() * list.length).floor() % list.length];

  static String _weighted(Mulberry32 random, List<(String, int)> entries) {
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.$2);
    var roll = random.next() * total;
    for (final entry in entries) {
      roll -= entry.$2;
      if (roll <= 0) return entry.$1;
    }
    return entries.last.$1;
  }

  static List<TripRecord> build(Map<String, CityDataset> cities) {
    final random = Mulberry32(20261025);
    final trips = <TripRecord>[];
    final today = AdminFormat.startOfDay(DateTime.now());
    final cityIds = cities.keys.toList(growable: false);
    var counter = 0;

    for (var dayOffset = 6; dayOffset >= 0; dayOffset -= 1) {
      final day = today.subtract(Duration(days: dayOffset));
      final count = 5 + (random.next() * 5).floor();

      for (var i = 0; i < count; i += 1) {
        if (cityIds.isEmpty) break;
        final cityId = _pick(random, cityIds);
        final city = cities[cityId]!;
        final active = city.vehicles.where((vehicle) => vehicle.active).toList();
        final pool = active.isNotEmpty ? active : city.vehicles;
        if (pool.isEmpty) continue;
        final vehicle = _pick(random, pool);

        final hour = 6 + (random.next() * 14).floor();
        final minute = (random.next() * 60).floor();
        var timestamp = DateTime(day.year, day.month, day.day, hour, minute);
        final now = DateTime.now();
        if (dayOffset == 0 && timestamp.isAfter(now)) {
          timestamp = now.subtract(Duration(minutes: ((random.next() * 90 + 5).floor())));
        }

        final distance = ((0.8 + random.next() * 12.6) * 10).round() / 10;
        final raw = vehicle.baseFare +
            math.max(0, distance - vehicle.baseDistanceKm) * vehicle.perKmRate;
        final discount = _weighted(random, <(String, int)>[
          ('none', 70),
          ('student', 15),
          ('senior', 8),
          ('pwd', 7),
        ]);
        final policy = city.farePolicy;
        final discounted = discount != 'none';
        final estimate =
            math.max(vehicle.minFare, raw) * (discounted ? 1 - policy.discountRate : 1);
        final passengers = 1 + (random.next() * 4).floor();
        final pakyaw = random.next() < 0.14;
        final status = _weighted(random, <(String, int)>[
          ('completed', 82),
          ('flagged', 12),
          ('disputed', 6),
        ]);
        final origin = random.next() < 0.5
            ? city.demoRoute.originName
            : _pick(random, _origins);
        var destination = random.next() < 0.5
            ? city.demoRoute.destinationName
            : _pick(random, _destinations);
        if (origin == destination) destination = 'Poblacion';

        trips.add(TripRecord(
          id: 'FF-${4820 + counter}',
          timestamp: timestamp,
          cityId: cityId,
          cityName: city.displayName,
          vehicleId: vehicle.vehicleId,
          vehicleName: vehicle.displayName,
          origin: origin,
          destination: destination,
          distanceKm: distance,
          durationMin: math.max(
            3,
            (distance / (14 + random.next() * 12) * 60).round(),
          ),
          passengers: passengers,
          pakyaw: pakyaw,
          discountType: DiscountType.parse(discount),
          estimate: roundMoney(estimate),
          fareMin: roundMoney(estimate * policy.customaryLeewayMin),
          fareMax: roundMoney(estimate * policy.customaryLeewayMax),
          status: TripStatus.parse(status),
          flagReason: status == 'completed' ? '' : _pick(random, _flagReasons),
          recordedVia: _weighted(random, <(String, int)>[
            ('Fare estimate', 72),
            ('Live trip recording', 28),
          ]),
        ));
        counter += 1;
      }
    }

    trips.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return trips;
  }
}

class AdminCsv {
  const AdminCsv._();

  static String _cell(Object? value) {
    final text = value == null ? '' : value.toString();
    if (text.contains(',') || text.contains('"') || text.contains('\n') || text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String build(List<List<Object?>> rows) =>
      rows.map((row) => row.map(_cell).join(',')).join('\r\n');

  static List<List<Object?>> tripRows(List<TripRecord> trips) {
    final rows = <List<Object?>>[
      <Object?>[
        'Trip ID', 'Timestamp', 'City', 'Vehicle', 'Origin', 'Destination',
        'Distance (km)', 'Duration (min)', 'Passengers', 'Pakyaw', 'Discount',
        'Estimate (PHP)', 'Range min (PHP)', 'Range max (PHP)', 'Status', 'Notes',
        'Recorded via',
      ],
    ];
    for (final trip in trips) {
      rows.add(<Object?>[
        trip.id,
        AdminFormat.dateTime(trip.timestamp),
        trip.cityName,
        trip.vehicleName,
        trip.origin,
        trip.destination,
        trip.distanceKm.toStringAsFixed(1),
        trip.durationMin,
        trip.passengers,
        trip.pakyaw ? 'Yes' : 'No',
        trip.discountType.csvLabel,
        trip.estimate.toStringAsFixed(2),
        trip.fareMin.toStringAsFixed(2),
        trip.fareMax.toStringAsFixed(2),
        trip.status.name,
        trip.flagReason,
        trip.recordedVia,
      ]);
    }
    return rows;
  }

  static bool download(String filename, List<List<Object?>> rows) {
    AdminPlatform.downloadText(filename, build(rows), 'text/csv;charset=utf-8');
    return true;
  }
}
