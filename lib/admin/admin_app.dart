import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'admin_scope.dart';
import 'data/admin_store.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'theme/admin_theme.dart';
import 'widgets/admin_ui.dart';

/// Root of the FareFair admin console.
///
/// Owns the single [AdminStore] and swaps between the sign-in screen and the
/// workspace shell as the session changes.
class AdminApp extends StatefulWidget {
  const AdminApp({super.key});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  final AdminStore _store = AdminStore();

  @override
  void initState() {
    super.initState();
    _store.init();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScope(
      store: _store,
      child: MaterialApp(
        title: 'FareFair Admin',
        debugShowCheckedModeBanner: false,
        theme: AdminTheme.build(),
        scrollBehavior: const _AdminScrollBehavior(),
        home: const _AdminGate(),
      ),
    );
  }
}

/// Waits for the bundled datasets before deciding what to show, then renders
/// either the sign-in screen or the shell.
class _AdminGate extends StatelessWidget {
  const _AdminGate();

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);

    if (store.loading && store.data == null) {
      return const Scaffold(
        backgroundColor: AdminColors.bg,
        body: AdminLoading(),
      );
    }

    if (store.user == null) {
      return const AdminLoginScreen();
    }

    return const AdminShell();
  }
}

/// Lets the console scroll with a trackpad, mouse wheel and touch drags on
/// every platform, including desktop web where drag scrolling is off by
/// default.
class _AdminScrollBehavior extends MaterialScrollBehavior {
  const _AdminScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}

/// Rebuilds whenever the store notifies, independently of [AdminScope].
///
/// Kept for screens that need to react to store changes while remaining
/// mounted across route swaps.
class AdminStoreListener extends StatelessWidget {
  const AdminStoreListener({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    AdminScope.of(context);
    return builder(context);
  }
}
