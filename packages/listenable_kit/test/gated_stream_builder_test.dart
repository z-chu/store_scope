import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

void main() {
  late StreamController<int> controller;
  late ValueNotifier<bool> visible;
  late List<int> built;

  setUp(() {
    controller = StreamController<int>.broadcast();
    visible = ValueNotifier(true);
    built = [];
  });

  tearDown(() async {
    await controller.close();
    visible.dispose();
  });

  /// Broadcast streams deliver in a microtask: flush it with `idle()` before
  /// `pump()`, or the event slips into the next frame and the rebuilds the
  /// assertions see are off by one.
  Future<void> emit(WidgetTester tester, int value) async {
    controller.add(value);
    await tester.idle();
    await tester.pump();
  }

  Future<void> pump(WidgetTester tester, {ValueListenable<bool>? gate}) {
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GatedStreamBuilder<int>(
          stream: controller.stream,
          initialData: 0,
          visible: gate,
          builder: (context, data) {
            built.add(data);
            return Text('$data');
          },
        ),
      ),
    );
  }

  testWidgets('while visible it follows the stream, like StreamBuilder', (
    tester,
  ) async {
    await pump(tester, gate: visible);
    expect(built, [0]);

    await emit(tester, 1);
    await emit(tester, 2);

    expect(built, [0, 1, 2]);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets(
    'while hidden it does not rebuild and keeps showing the old value',
    (tester) async {
      await pump(tester, gate: visible);
      await emit(tester, 1);
      built.clear();

      visible.value = false;
      await tester.pump();

      await emit(tester, 2);
      await emit(tester, 3);

      expect(built, isEmpty, reason: 'no rebuild while hidden');
      expect(
        find.text('1'),
        findsOneWidget,
        reason: 'keeps the old value, nothing cleared',
      );
    },
  );

  testWidgets(
    'on becoming visible it shows the latest value, not a snapshot from when it was hidden',
    (tester) async {
      await pump(tester, gate: visible);
      await emit(tester, 1);

      visible.value = false;
      await tester.pump();
      await emit(tester, 2);
      await emit(tester, 3);
      await emit(tester, 9);
      built.clear();

      visible.value = true;
      await tester.pump();

      expect(
        built,
        [9],
        reason:
            'one rebuild, with the latest value 9; 2 and 3 are not replayed',
      );
      expect(find.text('9'), findsOneWidget);
    },
  );

  testWidgets(
    'no extra rebuild on becoming visible if nothing arrived while hidden',
    (tester) async {
      await pump(tester, gate: visible);
      await emit(tester, 1);

      visible.value = false;
      await tester.pump();
      built.clear();

      visible.value = true;
      await tester.pump();

      expect(built, isEmpty);
    },
  );

  testWidgets('without visible: and outside any scope it is not gated', (
    tester,
  ) async {
    await pump(tester, gate: null);
    await emit(tester, 1);
    await emit(tester, 2);

    expect(built, [0, 1, 2]);
  });

  testWidgets('without visible: it follows the nearest VisibilityScope', (
    tester,
  ) async {
    final currentIndex = ValueNotifier(0);
    addTearDown(currentIndex.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: VisibilityScope.indexed(
          index: 0,
          currentIndex: currentIndex,
          child: GatedStreamBuilder<int>(
            stream: controller.stream,
            initialData: 0,
            builder: (context, data) {
              built.add(data);
              return Text('$data');
            },
          ),
        ),
      ),
    );
    await emit(tester, 1);
    built.clear();

    currentIndex.value = 1;
    await tester.pump();
    await emit(tester, 2);
    expect(built, isEmpty, reason: 'hidden after switching away');

    currentIndex.value = 0;
    await tester.pump();
    expect(built, [
      2,
    ], reason: 'switching back shows the latest value in the same frame');
  });

  testWidgets('keeps the subscription while hidden', (tester) async {
    await pump(tester, gate: visible);
    visible.value = false;
    await tester.pump();
    expect(controller.hasListener, isTrue);
  });
}
