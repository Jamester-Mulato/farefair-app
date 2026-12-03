import 'dart:convert';

import '../platform/admin_platform.dart';

class AdminKeys {
  const AdminKeys._();

  static const String session = 'farefair.admin.session.v1';
  static const String overrides = 'farefair.admin.overrides.v1';
  static const String audit = 'farefair.admin.audit.v1';
  static const String lockout = 'farefair.admin.lockout.v1';
  static const String lastUser = 'farefair.admin.lastuser.v1';
}

/// Typed access to the platform store. All JSON lives in one place so the
/// in-memory and browser implementations behave identically.
class AdminStorage {
  const AdminStorage._();

  static Map<String, dynamic>? readMap(String key, {bool session = false}) {
    final raw = session ? AdminPlatform.readSession(key) : AdminPlatform.readLocal(key);
    return _decodeMap(raw);
  }

  static List<dynamic>? readList(String key, {bool session = false}) {
    final raw = session ? AdminPlatform.readSession(key) : AdminPlatform.readLocal(key);
    return _decodeList(raw);
  }

  static String? readString(String key, {bool session = false}) {
    return session ? AdminPlatform.readSession(key) : AdminPlatform.readLocal(key);
  }

  static void writeJson(String key, Object? value, {bool session = false}) {
    final encoded = jsonEncode(value);
    if (session) {
      AdminPlatform.writeSession(key, encoded);
    } else {
      AdminPlatform.writeLocal(key, encoded);
    }
  }

  static void writeString(String key, String value, {bool session = false}) {
    if (session) {
      AdminPlatform.writeSession(key, value);
    } else {
      AdminPlatform.writeLocal(key, value);
    }
  }

  static void remove(String key, {bool session = false}) {
    if (session) {
      AdminPlatform.removeSession(key);
    } else {
      AdminPlatform.removeLocal(key);
    }
  }

  static Map<String, dynamic>? _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static List<dynamic>? _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
