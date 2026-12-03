import 'dart:convert';
// The admin console targets web only and avoids adding package:web as a
// dependency; dart:html is still the simplest storage/Blob bridge here.
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Browser implementation: localStorage for durable state, sessionStorage for
/// the signed-in session, plus a Blob download for CSV exports.
class AdminPlatform {
  static String? readLocal(String key) => html.window.localStorage[key];
  static void writeLocal(String key, String value) => html.window.localStorage[key] = value;
  static void removeLocal(String key) => html.window.localStorage.remove(key);

  static String? readSession(String key) => html.window.sessionStorage[key];
  static void writeSession(String key, String value) => html.window.sessionStorage[key] = value;
  static void removeSession(String key) => html.window.sessionStorage.remove(key);

  static void downloadText(String filename, String content, String mimeType) {
    final bytes = utf8.encode('\uFEFF$content');
    final blob = html.Blob(<Object>[bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..download = filename
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
  }
}
