import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' hide Size;

import 'config/mapbox_config.dart';
import 'services/offline_map_service.dart';
import 'services/survey_mode.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';
import 'state/trip_state.dart';
import 'screens/main_navigation_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mapbox public access token powering the Fare Map basemap. Public tokens
  // are designed for client embedding; override the value at build/run time
  // with --dart-define ACCESS_TOKEN=pk... whenever the token is rotated.
  MapboxOptions.setAccessToken(mapboxAccessToken);
  // Downloaded province tiles are consulted before the network, so the map
  // keeps rendering when the phone leaves coverage.
  MapboxMapsOptions.setTileStoreUsageMode(TileStoreUsageMode.READ_AND_UPDATE);
  // Sticky-immersive fullscreen: the system status and navigation bars stay
  // hidden by default and only reveal transiently on edge swipes, hiding
  // themselves again moments later.
  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
    overlays: [],
  );

  // The transiently revealed overlays float transparently over the app's
  // glass UI instead of banding the screen with opaque system chrome.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Restore the last audience (LGU personnel / Drivers) before the first
  // frame so the Ordinances window opens on the right instrument.
  await SurveyModeStore.load();

  runApp(const FareFairApp());

  // Fire-and-forget: pulls the published fare seed and pushes any saved trips
  // that have not reached the server yet. The app never waits on it.
  SyncService.instance.init();
  // One-time province pack; the map reads it before asking the network.
  unawaited(OfflineMapService.instance.ensureDownloaded());
}

class FareFairApp extends StatefulWidget {
  const FareFairApp({super.key});

  @override
  State<FareFairApp> createState() => _FareFairAppState();
}

class _FareFairAppState extends State<FareFairApp> {
  final TripState _tripState = TripState(
    historySyncInterval: SyncService.reconcileInterval,
  );

  @override
  void initState() {
    super.initState();
    _tripState.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tripState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FareFair Mindanao',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      scrollBehavior: const LiquidScrollBehavior(),
      home: MainNavigationScreen(tripState: _tripState),
    );
  }
}
