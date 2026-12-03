import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/trip_record.dart';

/// On-device persistence for the trip history.
///
/// The history used to live only in memory, so it vanished when the app
/// process ended. Records are now written to `trip_history.json` in the app
/// support directory: newest first, capped at [maxRecords], best effort — a
/// failed write never blocks recording a trip.
class TripHistoryStore {
  TripHistoryStore._();

  static const String _fileName = 'trip_history.json';

  /// Upper bound on persisted records; the oldest are dropped first.
  static const int maxRecords = 200;

  static Future<File> _file() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  static Future<List<TripRecord>> load() async {
    try {
      return await _read(await _file());
    } catch (_) {
      // A missing or corrupt file simply means an empty history.
      return const <TripRecord>[];
    }
  }

  /// Every trip the device can still find, including files written by older
  /// builds and the sync outbox.
  ///
  /// The history used to live in the application-support directory; a previous
  /// release wrote it beside the outbox in the documents directory, and the
  /// outbox itself uses the sync wire shape. Reading both directories and both
  /// shapes is what lets an in-place update recover the rides the old app never
  /// managed to send.
  static Future<List<TripRecord>> loadAll() async {
    final List<Directory> dirs = <Directory>[];
    try {
      dirs.add(await getApplicationSupportDirectory());
    } catch (_) {}
    try {
      dirs.add(await getApplicationDocumentsDirectory());
    } catch (_) {}

    final Map<String, TripRecord> byId = <String, TripRecord>{};
    for (final Directory dir in dirs) {
      for (final String name in <String>[
        _fileName,
        'farefair_outbox.json',
      ]) {
        final File file = File('${dir.path}${Platform.pathSeparator}$name');
        for (final TripRecord record in await _read(file)) {
          final String id = record.id.isNotEmpty
              ? record.id
              : 'legacy-${record.timestamp.millisecondsSinceEpoch}-${byId.length}';
          final TripRecord stable =
              record.id == id ? record : record.withId(id);
          byId.putIfAbsent(id, () => stable);
        }
      }
    }

    final List<TripRecord> merged = byId.values.toList();
    merged.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return merged;
  }

  static Future<List<TripRecord>> _read(File file) async {
    try {
      if (!await file.exists()) return const <TripRecord>[];
      final Object? decoded = jsonDecode(await file.readAsString());
      final List<dynamic> entries;
      if (decoded is Map && decoded['trips'] is List) {
        entries = decoded['trips'] as List<dynamic>;
      } else if (decoded is List) {
        entries = decoded;
      } else if (decoded is Map) {
        entries = <dynamic>[decoded];
      } else {
        return const <TripRecord>[];
      }
      return <TripRecord>[
        for (final dynamic entry in entries)
          if (entry is Map)
            TripRecord.fromJson(entry.cast<String, Object?>()),
      ];
    } catch (_) {
      return const <TripRecord>[];
    }
  }

  static Future<void> save(List<TripRecord> trips) async {
    try {
      final File file = await _file();
      final List<TripRecord> capped = trips.length > maxRecords
          ? trips.sublist(0, maxRecords)
          : trips;
      await file.writeAsString(
        jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'trips': <Map<String, Object?>>[
            for (final TripRecord trip in capped) trip.toJson(),
          ],
        }),
        flush: true,
      );
    } catch (_) {
      // Best effort: the in-memory list still serves this run.
    }
  }

  static Future<void> clear() async {
    try {
      final File file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Nothing to clean up.
    }
  }
}
