import 'package:farefair/services/fare_matrix_selector.dart';
import 'package:farefair/widgets/printed_place_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const List<FarePlaceOption> _bayAng = <FarePlaceOption>[
  FarePlaceOption(
    placeId: 'barangay:bay_ang',
    label: 'Bay-ang',
    regular: 20,
    discounted: 16,
    row: 5,
    printedFrom: 'Poblacion',
    printedTo: 'Bay-ang',
    isBareBarangay: true,
  ),
  FarePlaceOption(
    placeId: 'bung_aw_bay_ang',
    label: 'Bung-Aw, Bay-Ang',
    regular: 35,
    discounted: 28,
    row: 7,
    printedFrom: 'Poblacion or Terminal',
    printedTo: 'Bung-Aw, Bay-Ang',
    isBareBarangay: false,
  ),
  FarePlaceOption(
    placeId: 'dal_as_bay_ang',
    label: 'Dal-As, Bay-Ang',
    regular: 35,
    discounted: 28,
    row: 8,
    printedFrom: 'Poblacion or Terminal',
    printedTo: 'Dal-As, Bay-Ang',
    isBareBarangay: false,
  ),
  FarePlaceOption(
    placeId: 'bugho_bay_ang',
    label: 'Bugho, Bay-Ang',
    regular: 40,
    discounted: 32,
    row: 6,
    printedFrom: 'Poblacion or Terminal',
    printedTo: 'Bugho, Bay-Ang',
    isBareBarangay: false,
  ),
];

/// A screen with a button that opens the sheet exactly as the recording card
/// does, capturing the result.
class _Harness extends StatefulWidget {
  const _Harness({this.selectedPlaceId});

  final String? selectedPlaceId;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  PrintedPlacePickerResult? result;

  Future<void> open() async {
    final PrintedPlacePickerResult? picked =
        await showModalBottomSheet<PrintedPlacePickerResult>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (BuildContext sheet) => PrintedPlacePicker(
            title: 'Choose your drop-off',
            barangay: 'Bay-ang',
            options: _bayAng,
            selectedPlaceId: widget.selectedPlaceId,
          ),
        );
    if (!mounted) return;
    setState(() => result = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextButton(onPressed: open, child: const Text('open')),
            Text(result == null ? 'none' : 'picked:${result!.option?.placeId}'),
          ],
        ),
      ),
    );
  }
}

Future<_HarnessState> _pumpHarness(
  WidgetTester tester, {
  String? selectedPlaceId,
}) async {
  tester.view.physicalSize = const Size(720, 1612);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: _Harness(selectedPlaceId: selectedPlaceId)),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return tester.state<_HarnessState>(find.byType(_Harness));
}

void main() {
  testWidgets('lists every printed place with its row and amount', (
    WidgetTester tester,
  ) async {
    await _pumpHarness(tester);

    expect(find.text('Choose your drop-off'), findsOneWidget);
    expect(find.textContaining('ordinance prints 4 fares'), findsOneWidget);
    for (final FarePlaceOption option in _bayAng) {
      expect(find.text(option.label), findsOneWidget);
    }
    expect(find.text('₱20'), findsOneWidget);
    expect(find.text('₱40'), findsOneWidget);
    expect(find.textContaining('Row 5: Poblacion → Bay-ang'), findsOneWidget);
    expect(find.textContaining('· whole barangay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Bugho returns its own row, not the barangay row', (
    WidgetTester tester,
  ) async {
    final _HarnessState harness = await _pumpHarness(tester);

    await tester.tap(find.text('Bugho, Bay-Ang'));
    await tester.pumpAndSettle();

    expect(harness.result?.option?.placeId, 'bugho_bay_ang');
    expect(harness.result?.option?.row, 6);
    expect(harness.result?.option?.regular, 40);
    expect(find.text('picked:bugho_bay_ang'), findsOneWidget);
  });

  testWidgets('the boundary-only action clears the choice', (
    WidgetTester tester,
  ) async {
    final _HarnessState harness = await _pumpHarness(tester);

    await tester.tap(find.text('Use the Bay-ang boundary only'));
    await tester.pumpAndSettle();

    expect(harness.result, isNotNull);
    expect(harness.result?.option, isNull);
  });

  testWidgets('an existing choice is marked in the list', (
    WidgetTester tester,
  ) async {
    await _pumpHarness(tester, selectedPlaceId: 'bugho_bay_ang');

    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
