import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farefair/main.dart';
import 'package:farefair/widgets/rolling_number_text.dart';

void main() {
  testWidgets('FareFair app smoke test and tab switching', (WidgetTester tester) async {
    await tester.pumpWidget(const FareFairApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Verify FareFair title is present
    expect(find.text('FareFair'), findsOneWidget);

    // Switch to History tab
    await tester.tap(find.text('History'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Trip History'), findsOneWidget);

    // Switch to the fare matrix tab
    await tester.tap(find.text('Ordinances'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Fare Reference'), findsOneWidget);

    // Switch to Vehicles tab
    await tester.tap(find.text('Vehicles'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Select vehicle type'), findsOneWidget);
  });

  testWidgets('RollingNumberText animates value changes without duplicate key errors', (WidgetTester tester) async {
    String currentValue = '1.0';

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: RollingNumberText(
                value: currentValue,
                style: const TextStyle(fontSize: 16),
              ),
              floatingActionButton: FloatingActionButton(
                onPressed: () {
                  setState(() {
                    currentValue = '2.5';
                  });
                },
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('1.0'), findsOneWidget);

    // Trigger value change
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump(const Duration(milliseconds: 100)); // Halfway through transition
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2.5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
