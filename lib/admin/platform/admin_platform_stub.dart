/// In-memory fallback used on non-web targets (desktop, mobile, tests).
class AdminPlatform {
  static final Map<String, String> _local = <String, String>{};
  static final Map<String, String> _session = <String, String>{};

  static String? readLocal(String key) => _local[key];
  static void writeLocal(String key, String value) => _local[key] = value;
  static void removeLocal(String key) => _local.remove(key);

  static String? readSession(String key) => _session[key];
  static void writeSession(String key, String value) => _session[key] = value;
  static void removeSession(String key) => _session.remove(key);

  static void downloadText(String filename, String content, String mimeType) {
    // Not available outside the browser; callers fall back to a toast.
  }
}
