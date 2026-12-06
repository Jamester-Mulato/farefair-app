import 'dart:io';

import 'package:farefair/admin/admin_scope.dart';
import 'package:farefair/admin/data/admin_store.dart';
import 'package:farefair/admin/screens/login_screen.dart';
import 'package:farefair/admin/screens/shell.dart';
import 'package:farefair/admin/theme/admin_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Visual snapshots of the admin console.
///
/// Run with:
///   flutter test test/admin/admin_golden_test.dart --update-goldens
///
/// The output lands in test/admin/goldens and is rendered with the host fonts
/// so the snapshots are readable (the default test font draws boxes).
/// Admin snapshots include a Lottie animation, so a frame can land a few
/// subpixels differently between runs. Allow a 0.2% drift; anything larger
/// still fails and writes the usual failure artefacts.
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile);

  static const double _maxDiffPercent = 0.2;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _maxDiffPercent) {
      result.dispose();
      return true;
    }
    final double percent = result.diffPercent;
    result.dispose();
    throw FlutterError(
      'Golden "$golden" differs by ${percent.toStringAsFixed(2)}% '
      '(tolerance $_maxDiffPercent%).',
    );
  }
}

void main() {
  if (!Platform.isWindows) {
    test(
      'admin golden tests are Windows-only',
      () {},
      skip: 'Goldens are generated on Windows; font rasterization differs on Linux.',
    );
    return;
  }

  TestWidgetsFlutterBinding.ensureInitialized();
  goldenFileComparator = _TolerantGoldenComparator(
    Uri.file('test/admin/admin_golden_test.dart'),
  );

  setUpAll(_loadHostFonts);

  testWidgets('login screen (wide)', (tester) async {
    await _pumpLogin(tester, const Size(1440, 900));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/login_wide.png'),
    );
  });

  testWidgets('login screen (narrow)', (tester) async {
    await _pumpLogin(tester, const Size(420, 860));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/login_narrow.png'),
    );
  });

  testWidgets('workspace pages (wide)', (tester) async {
    final store = await _bootStore(tester);
    await _pumpShell(tester, store, const Size(1440, 900));

    for (final route in AdminRoute.values) {
      store.navigate(route);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${route.name}_wide.png'),
      );
    }

    store.dispose();
  });

  testWidgets('workspace overview (narrow)', (tester) async {
    final store = await _bootStore(tester);
    await _pumpShell(tester, store, const Size(420, 860));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/overview_narrow.png'),
    );
    store.dispose();
  });
}

Future<AdminStore> _bootStore(WidgetTester tester) async {
  final store = AdminStore();
  await tester.runAsync(() async {
    await store.init();
    final result = await store.login('jamester.mulato', 'mulato.jamester');
    expect(result.ok, isTrue, reason: result.error);
  });
  return store;
}

Future<void> _pumpLogin(WidgetTester tester, Size size) async {
  await _configure(tester, size);
  final store = AdminStore();
  addTearDown(store.dispose);
  await tester.pumpWidget(_wrap(store, const AdminLoginScreen()));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _pumpShell(WidgetTester tester, AdminStore store, Size size) async {
  await _configure(tester, size);
  await tester.pumpWidget(_wrap(store, const AdminShell()));
  await tester.pumpAndSettle();
}

Widget _wrap(AdminStore store, Widget home) {
  final theme = AdminTheme.build();
  return AdminScope(
    store: store,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _withHostFont(theme),
      home: home,
    ),
  );
}

/// Test-only: the default test font draws boxes, so every themed text style is
/// pointed at the host Roboto so the snapshots are legible.
ThemeData _withHostFont(ThemeData theme) {
  const family = 'Roboto';
  TextStyle? font(TextStyle? style) => style?.copyWith(fontFamily: family);
  ButtonStyle? button(ButtonStyle? style) => style?.copyWith(
        textStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => font(style.textStyle?.resolve(states)),
        ),
      );

  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: family),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: family),
    dialogTheme: theme.dialogTheme.copyWith(
      titleTextStyle: font(theme.dialogTheme.titleTextStyle),
      contentTextStyle: font(theme.dialogTheme.contentTextStyle),
    ),
    snackBarTheme: theme.snackBarTheme.copyWith(
      contentTextStyle: font(theme.snackBarTheme.contentTextStyle),
    ),
    tooltipTheme: theme.tooltipTheme.copyWith(
      textStyle: font(theme.tooltipTheme.textStyle),
    ),
    filledButtonTheme: FilledButtonThemeData(style: button(theme.filledButtonTheme.style)),
    outlinedButtonTheme:
        OutlinedButtonThemeData(style: button(theme.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: button(theme.textButtonTheme.style)),
  );
}

Future<void> _configure(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<void> _loadHostFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    var loaded = 0;
    for (final path in paths) {
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      loaded += 1;
    }
    if (loaded > 0) await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final fonts = '$flutterRoot\\bin\\cache\\artifacts\\material_fonts';
    await load('Roboto', <String>['$fonts\\roboto-regular.ttf']);
    await load('MaterialIcons', <String>['$fonts\\materialicons-regular.otf']);
    // Not shipped with the SDK; the console only uses these for the brand
    // serif and for monospaced ids.
    await load('monospace', <String>[r'C:\Windows\Fonts\consola.ttf']);
    await load('Georgia', <String>[r'C:\Windows\Fonts\georgia.ttf']);
    return;
  }

  const systemFonts = r'C:\Windows\Fonts';
  await load('Roboto', <String>['$systemFonts\\segoeui.ttf']);
  await load('monospace', <String>['$systemFonts\\consola.ttf']);
  await load('Georgia', <String>['$systemFonts\\georgia.ttf']);
}
