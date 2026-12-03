import 'package:flutter/widgets.dart';

import 'data/admin_store.dart';

/// Provides the single [AdminStore] to the widget tree and rebuilds dependants
/// whenever the store notifies.
class AdminScope extends InheritedNotifier<AdminStore> {
  const AdminScope({
    super.key,
    required AdminStore store,
    required super.child,
  }) : super(notifier: store);

  static AdminStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AdminScope>();
    assert(scope != null, 'AdminScope is missing from the widget tree.');
    return scope!.notifier!;
  }

  /// Reads the store without subscribing to notifications.
  static AdminStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AdminScope>();
    assert(scope != null, 'AdminScope is missing from the widget tree.');
    return scope!.notifier!;
  }
}
