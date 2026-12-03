import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Which FareFair server this device talks to.
///
/// The address used to be a compile-time constant, so moving the API meant
/// rebuilding and reinstalling the APK. That is wrong for a public app: a
/// phone roams between networks, and the server moves between hosts. The
/// compiled value is now only a first-run default; whatever the operator saves
/// here wins, survives restarts, and takes effect on the next sync.
class ServerConfig {
  ServerConfig._();

  /// Build-time default: `--dart-define=FAREFAIR_API_BASE=https://…`.
  ///
  /// The shipped app must reach the hosted API even when no operator override
  /// was saved. Local development can still point at a local server with the
  /// dart-define or the saved override.
  static const String compiledDefault = String.fromEnvironment(
    'FAREFAIR_API_BASE',
    defaultValue: 'https://farefair-api.onrender.com',
  );

  static const String _fileName = 'server.json';

  static String _baseUrl = compiledDefault;
  static bool _loaded = false;
  static File? _file;

  /// The address in use right now, always without a trailing slash.
  static String get baseUrl => _baseUrl;

  /// True when the operator overrode the compiled default.
  static bool get isOverridden => _baseUrl != _normalize(compiledDefault);

  static bool get isCompiledDefault => !isOverridden;

  /// Reads the saved override once. Safe to call repeatedly.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final Directory dir = await getApplicationSupportDirectory();
      final File file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      _file = file;
      if (!await file.exists()) return;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is Map && decoded['baseUrl'] is String) {
        final String saved = _normalize(decoded['baseUrl'] as String);
        if (saved.isNotEmpty) _baseUrl = saved;
      }
    } catch (_) {
      // A corrupt or unreadable file must never stop the app from starting:
      // fall back to the compiled default and let the next save overwrite it.
      _baseUrl = _normalize(compiledDefault);
    }
  }

  /// Saves a new address. Returns the normalized value that will be used, or
  /// throws [FormatException] when the input is not an absolute http(s) URL.
  static Future<String> save(String raw) async {
    final String url = _validate(raw);
    _baseUrl = url;
    await load(); // Ensure the directory handle exists before writing.
    final File file = _file ?? await _resolveFile();
    await file.writeAsString(jsonEncode(<String, String>{'baseUrl': url}));
    return url;
  }

  /// Removes the override and returns to the compiled default.
  static Future<String> reset() async {
    _baseUrl = _normalize(compiledDefault);
    await load();
    final File file = _file ?? await _resolveFile();
    if (await file.exists()) await file.delete();
    return _baseUrl;
  }

  static Future<File> _resolveFile() async {
    final Directory dir = await getApplicationSupportDirectory();
    final File file = File('${dir.path}${Platform.pathSeparator}$_fileName');
    await dir.create(recursive: true);
    _file = file;
    return file;
  }

  static String _validate(String raw) {
    final String url = _normalize(raw);
    if (url.isEmpty) {
      throw const FormatException('Enter the server address.');
    }
    final Uri? uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const FormatException('Enter a full address, e.g. https://api.example.com');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const FormatException('The address must start with http:// or https://');
    }
    return url;
  }

  static String _normalize(String raw) {
    return raw.trim().replaceAll(RegExp(r'/+$'), '');
  }
}
