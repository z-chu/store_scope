import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit_example/main.dart';

void main() {
  testWidgets('the label is not computed while its tab is hidden', (
    tester,
  ) async {
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining(r'$'), findsOneWidget);

    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    final state = tester.state<State>(find.byType(Shell)) as dynamic;
    final computeCount = state.model.computeCount as ValueNotifier<int>;
    final before = computeCount.value;

    await tester.pump(const Duration(seconds: 3));
    expect(computeCount.value, before, reason: 'hidden: no computes');

    await tester.tap(find.text('Price'));
    await tester.pump();
    await tester.pump();
    expect(computeCount.value, before + 1, reason: 'computed once on return');

    await tester.pumpWidget(const SizedBox());
  });
}
