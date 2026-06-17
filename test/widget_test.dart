import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subnetics/main.dart';

void main() {
  testWidgets('ARENA renders the seeded plan and core panels', (tester) async {
    await tester.pumpWidget(const ArenaApp());
    await tester.pumpAndSettle();

    // Brand and the headline concept are present.
    expect(find.text('ARENA'), findsOneWidget);
    expect(find.text('DEMANDS'), findsOneWidget);
    expect(find.text('ROUTE SUMMARY'), findsOneWidget);

    // The seeded demands are placed.
    expect(find.text('Engineering'), findsWidgets);
    expect(find.text('Sales'), findsWidgets);

    // No overflow or paint exceptions during layout.
    expect(tester.takeException(), isNull);
  });

  testWidgets('adding a demand places another block', (tester) async {
    await tester.pumpWidget(const ArenaApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'department'), 'Lab');
    await tester.enterText(find.widgetWithText(TextField, 'hosts'), '12');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Lab'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
