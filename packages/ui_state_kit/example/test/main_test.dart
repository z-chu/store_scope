import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_state_kit_example/main.dart';

void main() {
  testWidgets('shows loading, then the list, then a retry button', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: FruitPage()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Apple'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Apple'), findsOneWidget);

    // The third call fails.
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Retry'), findsOneWidget);

    // Retry succeeds.
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Apple'), findsOneWidget);
  });
}
