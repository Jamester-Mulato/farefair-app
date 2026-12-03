import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../models/trip_record.dart';
import 'fare_instrument_catalog.dart';
import 'fare_reference_repository.dart';
import 'fare_seed_store.dart';
import 'server_config.dart';

/// Background exchange between the device and FareFair's server.
///
/// One request does both directions: saved trips go up, and the current fare
/// seed comes down when the server has a newer one.
///
/// Two properties matter more than throughput:
///
///  * **Nothing is dropped on a guess.** Trips are written to disk before the
///    request leaves, and the server answers with the `clientTripId`s it now
///    holds. Only those are removed locally, so an interrupted or partial sync
///    keeps the rest queued instead of assuming they landed.
///  * **The server is woken before it is needed.** A hosted free instance stops
///    after a few idle minutes, so the app pings `/health` when it launches and
///    when it returns to the foreground. The boot then happens while the rider
///    is still filling in a trip, not when they save one.
class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  /// Bumped whenever the queue or the last result changes, so the History tab
  /// can show the live sync state without polling the service itself.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  void _changed() => revision.value += 1;

  /// Server address in use: the build-time default, unless the operator saved
  /// an override in [ServerConfig]. Changing servers never needs a rebuild.
  static String get baseUrl => ServerConfig.baseUrl;

  static const Duration _interval = Duration(seconds: 45);

  /// While the app is open, the server is pinged twice a second so a sleeping
  /// hosted instance never cold-starts under a rider. Kept deliberately short
  /// because the requirement is continuous liveness, not polling efficiency.
  static const Duration _healthInterval = Duration(milliseconds: 500);

  /// How often the local history is reconciled against the database.
  static const Duration reconcileInterval = Duration(milliseconds: 500);

  /// The API accepts at most 200 trips per request; 100 leaves room for a
  /// seed payload and keeps a long offline queue draining in several passes.
  static const int _batchSize = 100;

  /// Upper bound on batches per pass, so one sync can never spin forever.
  static const int _maxBatches = 10;

  final List<Map<String, Object?>> _outbox = <Map<String, Object?>>[];
  bool _loaded = false;
  bool _syncing = false;
  bool _waking = false;
  bool _reconciling = false;
  Timer? _timer;
  Timer? _healthTimer;
  AppLifecycleListener? _lifecycle;

  String _deviceId = '';
  int _seedVersion = 0;
  DateTime? _lastSyncAt;
  DateTime? _lastWakeAt;
  DateTime? _lastSeedNudgeAt;
  String? _lastError;

  int get pendingCount => _outbox.length;
  int get seedVersion => _seedVersion;
  DateTime? get lastSyncAt => _lastSyncAt;
  DateTime? get lastWakeAt => _lastWakeAt;
  String? get lastError => _lastError;

  /// The address this device is talking to, for display in settings.
  String get serverUrl => baseUrl;

  /// Applies a new server address and tries it straight away, so the operator
  /// sees the result instead of waiting for the next 45-second tick.
  Future<String> setServer(String raw) async {
    final String url = await ServerConfig.save(raw);
    _lastError = null;
    unawaited(wake());
    unawaited(syncNow());
    return url;
  }

  /// Returns to the address compiled into the build.
  Future<String> resetServer() async {
    final String url = await ServerConfig.reset();
    _lastError = null;
    unawaited(wake());
    unawaited(syncNow());
    return url;
  }

  Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    await ServerConfig.load();
    _deviceId = await _loadDeviceId();
    await _loadOutbox();
    _seedVersion = await FareSeedStore.version();
    _timer = Timer.periodic(_interval, (_) => unawaited(syncNow()));
    // Continuous liveness: the hosted API is pinged while the app process is
    // alive, including while the activity is in the background (the Android
    // foreground service keeps that process out of the cached bucket).
    _healthTimer = Timer.periodic(_healthInterval, (_) => unawaited(wake()));
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(wake());
        unawaited(syncNow());
      },
    );
    unawaited(wake());
    unawaited(syncNow());
  }

  /// Queues a saved ride and tries to send it immediately.
  Future<void> enqueue(TripRecord trip) async {
    await init();
    final Map<String, Object?> entry = tripToSyncJson(trip);
    if (_outbox.any(
      (Map<String, Object?> row) =>
          row['clientTripId'] == entry['clientTripId'],
    )) {
      return;
    }
    _outbox.add(entry);
    await _saveOutbox();
    _changed();
    unawaited(syncNow());
  }

  /// Starts a sleeping server without needing a trip to send.
  ///
  /// Best effort by design: if the device is offline this does nothing, and
  /// [syncNow] stays the thing that reports a real failure.
  Future<void> wake() async {
    if (_waking) return;
    _waking = true;
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      final HttpClientRequest request = await client.getUrl(
        Uri.parse('${_origin()}/health').replace(
          queryParameters: <String, String>{
            'cityId': 'cabadbaran',
            'vehicleId': 'tricycle',
          },
        ),
      );
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 75),
      );
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode == 200 && text.isNotEmpty) {
        try {
          final Map<String, Object?> body = (jsonDecode(text) as Map)
              .cast<String, Object?>();
          final int remote = (body['seedVersion'] as num?)?.toInt() ?? 0;
          if (remote > _seedVersion) _nudgeSeedSync();
        } catch (_) {
          // A malformed health body is not a reason to stop the app.
        }
      }
      _lastWakeAt = DateTime.now();
    } catch (_) {
      // Offline, or the server is still booting. syncNow() will retry soon.
    } finally {
      _waking = false;
      client.close(force: true);
    }
  }

  /// The health ping is the app's fastest channel. When it reports a newer
  /// published seed, pull it immediately instead of waiting for the 45-second
  /// sync tick. A two-second throttle prevents a failed sync from hammering
  /// the API.
  void _nudgeSeedSync() {
    final DateTime now = DateTime.now();
    if (_lastSeedNudgeAt != null &&
        now.difference(_lastSeedNudgeAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastSeedNudgeAt = now;
    unawaited(syncNow());
  }

  /// Asks the database which of [trips] it already holds, and queues only the
  /// ones it does not. This is the half-second reconciler's worker: a trip that
  /// already landed is never re-sent, and a trip missing from the database is
  /// enqueued and pushed immediately.
  Future<void> reconcileHistory(List<TripRecord> trips) async {
    if (trips.isEmpty) return;
    await init();
    if (_reconciling) return;
    _reconciling = true;
    try {
      final List<String> ids = <String>{
        for (final TripRecord trip in trips) trip.id,
      }.toList(growable: false);
      final Set<String>? existing = await _postTripStatus(ids);
      if (existing == null) return;

      bool queued = false;
      for (final TripRecord trip in trips) {
        if (existing.contains(trip.id)) continue;
        final Map<String, Object?> entry = tripToSyncJson(trip);
        final Object? id = entry['clientTripId'];
        if (_outbox.any(
          (Map<String, Object?> row) => row['clientTripId'] == id,
        )) {
          continue;
        }
        _outbox.add(entry);
        queued = true;
      }
      if (queued) {
        await _saveOutbox();
        _changed();
        unawaited(syncNow());
      }
    } finally {
      _reconciling = false;
    }
  }

  /// POST /v1/trips/status — the database's answer for a set of trip ids.
  /// Null when the server cannot be reached, so callers never guess.
  Future<Set<String>?> _postTripStatus(List<String> ids) async {
    final Map<String, Object?> body = <String, Object?>{
      'deviceId': _deviceId,
      'clientTripIds': ids,
    };
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse('${_origin()}/v1/trips/status'),
      );
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) return null;
      final Map<String, Object?> decoded = (jsonDecode(text) as Map)
          .cast<String, Object?>();
      final List<dynamic> existing =
          decoded['existing'] as List<dynamic>? ?? const <dynamic>[];
      return existing.whereType<String>().toSet();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> syncNow() async {
    if (_syncing) return;
    _syncing = true;
    try {
      var batches = 0;
      while (batches < _maxBatches) {
        final List<Map<String, Object?>> batch = _outbox
            .take(_batchSize)
            .toList(growable: false);
        final Map<String, Object?> result = await _postSync(batch);
        batches += 1;

        await _applySeed(result['seed']);

        // An empty batch is the periodic seed poll; nothing to acknowledge.
        if (batch.isEmpty) break;

        final Set<String> acknowledged =
            (result['acknowledged'] as List?)?.whereType<String>().toSet() ??
            const <String>{};

        if (acknowledged.isEmpty) {
          _lastError =
              'The server accepted the request but acknowledged no trips.';
          break;
        }

        _outbox.removeWhere(
          (Map<String, Object?> entry) =>
              acknowledged.contains(entry['clientTripId']),
        );
        await _saveOutbox();

        if (_outbox.isEmpty) break;
      }

      _lastSyncAt = DateTime.now();
      if (_outbox.isEmpty) _lastError = null;
    } catch (error) {
      // Offline is the normal case on a commute; stay quiet and retry.
      _lastError = error.toString();
    } finally {
      _syncing = false;
      _changed();
    }
  }

  Future<Map<String, Object?>> _postSync(
    List<Map<String, Object?>> trips,
  ) async {
    final Map<String, Object?> body = <String, Object?>{
      'deviceId': _deviceId,
      'appVersion': '1.0.0',
      'seedVersion': _seedVersion,
      'cityId': 'cabadbaran',
      'trips': trips,
    };

    // A free hosted instance sleeps when idle and takes about a minute to
    // wake, so both windows have to outlast that.
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      final HttpClientRequest request = await client.postUrl(
        Uri.parse('${_origin()}/v1/sync'),
      );
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 75),
      );
      final String text = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      return (jsonDecode(text) as Map).cast<String, Object?>();
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _applySeed(Object? seed) async {
    if (seed is! Map) return;
    final Map<String, Object?> map = seed.cast<String, Object?>();
    final int version = (map['version'] as num?)?.toInt() ?? 0;
    final Object? payload = map['payload'];
    if (payload is Map && version > _seedVersion) {
      final Map<String, Object?> seed = payload.cast<String, Object?>();
      if (seed['audience'] != 'lgu') {
        // The commuter side is the bundled matrix. Remember that this version
        // was seen so the server stops resending it, but never replace the
        // LGU seed already on disk with a commuter one.
        _seedVersion = version;
        return;
      }
      await FareSeedStore.write(seed);
      _seedVersion = version;
      // Replace the in-memory reference immediately. Without this, a running
      // LGU screen keeps the old 122-row ordinance until the app is restarted.
      await FareReferenceRepository.instance.reload();
    }
  }

  String _origin() => baseUrl.replaceAll(RegExp(r'/+$'), '');

  Future<String> _loadDeviceId() async {
    try {
      final Directory dir = await getApplicationDocumentsDirectory();
      final File file = File(
        '${dir.path}${Platform.pathSeparator}farefair_device.json',
      );
      if (await file.exists()) {
        final Object? decoded = jsonDecode(await file.readAsString());
        if (decoded is Map && decoded['id'] is String) {
          return decoded['id'] as String;
        }
      }
      final String id =
          'dev-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
      await file.writeAsString(
        jsonEncode(<String, Object?>{'id': id}),
        flush: true,
      );
      return id;
    } catch (_) {
      return 'dev-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    }
  }

  Future<void> _loadOutbox() async {
    try {
      final Directory dir = await getApplicationDocumentsDirectory();
      final File file = File(
        '${dir.path}${Platform.pathSeparator}farefair_outbox.json',
      );
      if (!await file.exists()) return;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        for (final Object? entry in decoded) {
          if (entry is Map) _outbox.add(entry.cast<String, Object?>());
        }
      }
    } catch (_) {
      // A corrupt queue is dropped rather than blocking new rides.
    }
  }

  Future<void> _saveOutbox() async {
    try {
      final Directory dir = await getApplicationDocumentsDirectory();
      final File file = File(
        '${dir.path}${Platform.pathSeparator}farefair_outbox.json',
      );
      await file.writeAsString(jsonEncode(_outbox), flush: true);
    } catch (_) {
      // Best effort.
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _healthTimer?.cancel();
    _healthTimer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    revision.dispose();
  }
}

/// The wire shape for one saved trip. Kept beside the service so the outbox
/// and the request body can never drift apart.
Map<String, Object?> tripToSyncJson(TripRecord trip) {
  return <String, Object?>{
    'clientTripId': trip.id,
    'origin': trip.origin,
    'destination': trip.destination,
    'distanceKm': double.parse(trip.distanceKm.toStringAsFixed(2)),
    'durationSeconds': trip.durationSeconds,
    'passengers': trip.passengerCount,
    'isPakyaw': trip.isPakyaw,
    'discounted': trip.isDiscounted,
    'fareMin': trip.minCalculatedFare,
    'fareMax': trip.maxCalculatedFare,
    'farePaid': trip.farePaid,
    'fareRows': trip.fareRows,
    'fareBasis': trip.fareBasis,
    'instrumentId': FareInstrumentCatalog.forTrip(trip).id,
    'isComposed': trip.isComposed,
    'recordedAt': trip.timestamp.toUtc().toIso8601String(),
    'points': <List<Object?>>[
      for (final RoutePoint point in trip.routePoints.take(500))
        <Object?>[point.lat, point.lng, point.recordedAtMs ?? 0],
    ],
  };
}
