import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'fare_instrument_catalog.dart';

/// Which audience the app is presenting itself to during the survey.
///
/// This is a *framing* switch, never a pricing switch: both modes read the
/// same [FareMatrixSelector] result, so the amounts, the route rows and the
/// applied matrix are identical. What changes is which ordinance is treated
/// as the governing document and how the matrix is introduced:
///
///  * [lgu]    – the city's own ordinance (Cabadbaran SCO 2020-012) is the
///               subject: full text, legal basis, matrix rows beneath it.
///  * [driver] – the matrix in force is the subject, and the 2020 ordinance is
///               read as superseded/invalidated by the later posting.
///
/// The choice survives restarts because a survey session should not reset the
/// interviewer's last selection.
enum SurveyMode {
  lgu,
  driver;

  bool get isDriver => this == SurveyMode.driver;

  /// Label shown to the user. The driver-facing audience is presented as
  /// "Commuter" in the picker, since that is who reads the fare matrix.
  String get label => this == SurveyMode.lgu ? 'LGU personnel' : 'Commuter';

  String get shortLabel => this == SurveyMode.lgu ? 'LGU' : 'Commuter';

  /// The ordinance that governs this mode, or null when every instrument the
  /// dataset ships should be listed.
  String? get governingOrdinanceId =>
      this == SurveyMode.lgu ? FareInstrumentCatalog.lgu.id : null;
}

/// Process-wide holder for the selected mode.
///
/// A [ValueNotifier] rather than an InheritedWidget so the switcher can live
/// in any tab without threading a generic through the whole tree. Screens
/// listen to [value] (or use [ValueListenableBuilder]) and rebuild in place.
class SurveyModeStore {
  SurveyModeStore._();

  static final ValueNotifier<SurveyMode> mode = ValueNotifier<SurveyMode>(
    SurveyMode.driver,
  );

  static const String _fileName = 'survey_mode.json';
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final Directory dir = await getApplicationSupportDirectory();
      final File file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (!await file.exists()) return;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is Map && decoded['mode'] == SurveyMode.lgu.name) {
        mode.value = SurveyMode.lgu;
      } else if (decoded is Map && decoded['mode'] == SurveyMode.driver.name) {
        mode.value = SurveyMode.driver;
      }
    } catch (_) {
      // A missing or corrupt file keeps the commuter default.
    }
  }

  static Future<void> set(SurveyMode next) async {
    if (mode.value != next) mode.value = next;
    try {
      final Directory dir = await getApplicationSupportDirectory();
      final File file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      await file.writeAsString(
        jsonEncode(<String, String>{'mode': next.name}),
        flush: true,
      );
    } catch (_) {
      // Best effort: the in-memory selection still applies for this run.
    }
  }

  /// Flips between the two audiences; used by the segmented control.
  static Future<void> toggle() =>
      set(mode.value == SurveyMode.lgu ? SurveyMode.driver : SurveyMode.lgu);
}
