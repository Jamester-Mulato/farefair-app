import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// The last fare seed the server published, cached on the device.
///
/// The seed is written once per successful sync and read by
/// [FareReferenceRepository] when it builds the fare reference, so a newer
/// published matrix applies on the next load without an app release.
class FareSeedStore {
  FareSeedStore._();

  static const String _fileName = 'farefair_seed.json';

  static Future<File?> _file() async {
    try {
      final Directory dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}${Platform.pathSeparator}$_fileName');
    } catch (_) {
      return null;
    }
  }

  /// The cached seed map, or null when none was ever downloaded.
  static Future<Map<String, Object?>?> read() async {
    final File? file = await _file();
    if (file == null || !await file.exists()) return null;
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) return decoded.cast<String, Object?>();
    } catch (_) {
      // A corrupt cache is ignored; the bundled asset remains the source.
    }
    return null;
  }

  static Future<void> write(Map<String, Object?> seed) async {
    final File? file = await _file();
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode(seed), flush: true);
    } catch (_) {
      // Best effort: a failed cache must never block the app.
    }
  }

  static Future<int> version() async {
    final Map<String, Object?>? seed = await read();
    final Object? value = seed?['version'];
    return value is num ? value.toInt() : 0;
  }

  /// Drops a cached seed that no longer applies to this build (for example a
  /// commuter seed written before the commuter side became bundled-only).
  static Future<void> clear() async {
    final File? file = await _file();
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Best effort.
    }
  }
}
