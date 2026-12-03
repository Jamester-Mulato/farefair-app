import 'package:flutter/material.dart';

import 'admin_app.dart';

/// Entrypoint for the standalone Flutter admin console.
///
/// Run with:
///   flutter run -d chrome -t lib/admin/admin_main.dart
///
/// Build with:
///   flutter build web -t lib/admin/admin_main.dart
void main() {
  runApp(const AdminApp());
}
