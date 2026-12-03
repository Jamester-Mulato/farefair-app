import 'package:farefair/models/fare_reference.dart';
import 'package:farefair/screens/fare_matrix_screen.dart';
import 'package:farefair/services/fare_reference_repository.dart';
import 'package:farefair/services/survey_mode.dart';
import 'package:farefair/state/trip_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The Laws window is the rider-facing law list: it carries the city's own
  /// ordinance only, not the internal status chain.
  testWidgets('Laws window shows only the 2020-012 city ordinance', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The app defaults to the commuter matrix; this window is the hidden LGU
    // side, so the test asks for it explicitly.
    SurveyModeStore.mode.value = SurveyMode.lgu;
    addTearDown(() => SurveyModeStore.mode.value = SurveyMode.driver);

    final FareReference? reference = await tester.runAsync<FareReference?>(
      () => FareReferenceRepository.instance.load(),
    );
    expect(reference, isNotNull, reason: 'the packed reference must load');

    await tester.pumpWidget(
      MaterialApp(home: FareMatrixScreen(tripState: TripState())),
    );
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.text('Special City Ordinance No. 2020-012'), findsOneWidget);
    expect(find.text('1 OFFICIAL ORDINANCE'), findsOneWidget);

    // The other seeded instruments stay in the pack but not in this window.
    for (final String number in <String>[
      'City Ordinance No. 2026-011',
      'City Ordinance No. 2009-17',
      'CTFRB board matrix, 24 September 2026',
      'CSTMTF posting, 17 July 2026',
    ]) {
      expect(
        find.text(number),
        findsNothing,
        reason: '$number must not be listed as a city ordinance',
      );
    }

    // Reference-design rate strip: base fare is always visible, and a closed
    // per-route table is not misreported as a ₱0.00 per-km rate.
    expect(find.text('Base / minimum'), findsOneWidget);
    expect(find.text('₱9.00'), findsOneWidget);
    expect(find.text('Beyond the minimum'), findsOneWidget);
    expect(find.text('Closed table'), findsOneWidget);
    expect(find.textContaining('Per succeeding km'), findsNothing);

    // The accordion detail starts expanded for the in-force ordinance and
    // collapses on tap without losing the rate strip. (AnimatedCrossFade keeps
    // the hidden child in the tree, so the state is asserted, not the text.)
    expect(_crossFadeState(tester), CrossFadeState.showSecond);
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_crossFadeState(tester), CrossFadeState.showFirst);
    expect(find.text('₱9.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

CrossFadeState _crossFadeState(WidgetTester tester) {
  final AnimatedCrossFade fade = tester.widget<AnimatedCrossFade>(
    find.byType(AnimatedCrossFade),
  );
  return fade.crossFadeState;
}
