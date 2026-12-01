import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_state_example/main.dart';

void main() {
  testWidgets('loads, refreshes over old data, then fails with retry', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: FruitPage()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Apple'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Apple'), findsOneWidget, reason: 'old data stays');

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Cherry'), findsOneWidget);

    // Third call fails, but the old list stays.
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Cherry'), findsOneWidget);
  });
}
