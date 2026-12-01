import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

void main() {
  late ValueNotifier<bool> selected;
  ValueListenable<bool>? visible;

  setUp(() {
    selected = ValueNotifier(true);
    visible = null;
  });

  tearDown(() => selected.dispose());

  Widget probe() => Builder(
    builder: (context) {
      visible = VisibilityScope.of(context);
      return const SizedBox();
    },
  );

  Future<GlobalKey<NavigatorState>> pumpApp(WidgetTester tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: VisibilityScope(selected: selected, child: probe()),
      ),
    );
    await tester.pumpAndSettle();
    return navigator;
  }

  group('without a scope', () {
    testWidgets('of() is always visible', (tester) async {
      await tester.pumpWidget(probe());
      expect(visible, same(VisibilityScope.alwaysVisible));
      expect(visible!.value, isTrue);
    });
  });

  group('selected', () {
    testWidgets('flips right away and notifies, outside a frame', (
      tester,
    ) async {
      await tester.pumpWidget(
        VisibilityScope(selected: selected, child: probe()),
      );
      final changes = <bool>[];
      visible!.addListener(() => changes.add(visible!.value));

      expect(visible!.value, isTrue);
      selected.value = false;
      expect(changes, [false], reason: 'no frame needed');
      selected.value = true;
      expect(changes, [false, true]);
    });

    testWidgets('indexed: visible only while currentIndex == index', (
      tester,
    ) async {
      final currentIndex = ValueNotifier(0);
      addTearDown(currentIndex.dispose);
      await tester.pumpWidget(
        VisibilityScope.indexed(
          index: 1,
          currentIndex: currentIndex,
          child: probe(),
        ),
      );

      expect(visible!.value, isFalse);
      currentIndex.value = 1;
      expect(visible!.value, isTrue);
      currentIndex.value = 2;
      expect(visible!.value, isFalse);
    });

    testWidgets('indexed: a new index takes effect', (tester) async {
      final currentIndex = ValueNotifier(0);
      addTearDown(currentIndex.dispose);
      Widget scope(int index) => VisibilityScope.indexed(
        index: index,
        currentIndex: currentIndex,
        child: probe(),
      );
      await tester.pumpWidget(scope(0));
      expect(visible!.value, isTrue);

      await tester.pumpWidget(scope(1));
      await tester.pump();
      expect(visible!.value, isFalse);
    });
  });

  group('nesting', () {
    testWidgets('is the AND of every enclosing scope', (tester) async {
      final inner = ValueNotifier(true);
      addTearDown(inner.dispose);
      await tester.pumpWidget(
        VisibilityScope(
          selected: selected,
          child: VisibilityScope(selected: inner, child: probe()),
        ),
      );
      expect(visible!.value, isTrue);

      selected.value = false;
      expect(visible!.value, isFalse, reason: 'outer hidden');
      selected.value = true;
      inner.value = false;
      expect(visible!.value, isFalse, reason: 'inner hidden');
      inner.value = true;
      expect(visible!.value, isTrue);
    });
  });

  group('app foreground', () {
    tearDown(() {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      );
    });

    testWidgets('hidden while the app is in the background', (tester) async {
      await tester.pumpWidget(
        VisibilityScope(selected: selected, child: probe()),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(visible!.value, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(visible!.value, isTrue);
    });

    testWidgets('useAppForeground: false ignores it', (tester) async {
      await tester.pumpWidget(
        VisibilityScope(
          selected: selected,
          useAppForeground: false,
          child: probe(),
        ),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(visible!.value, isTrue);
    });
  });

  // Pins the Flutter behaviour VisibilityScope relies on (ADR 0003). If these
  // fail after a Flutter upgrade, the route coverage signal has changed.
  group('covered by a route (TickerMode)', () {
    testWidgets('a full-screen route hides it once the transition ends', (
      tester,
    ) async {
      final navigator = await pumpApp(tester);
      expect(visible!.value, isTrue);

      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(visible!.value, isTrue, reason: 'still visible mid-transition');

      await tester.pumpAndSettle();
      expect(visible!.value, isFalse);
    });

    testWidgets('pop shows it again from the first frame', (tester) async {
      final navigator = await pumpApp(tester);
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isFalse);

      navigator.currentState!.pop();
      await tester.pump();
      expect(visible!.value, isTrue);
    });

    testWidgets('a dialog does not hide it', (tester) async {
      final navigator = await pumpApp(tester);
      unawaited(
        showDialog<void>(
          context: navigator.currentContext!,
          builder: (_) => const Text('dialog'),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isTrue);
    });

    testWidgets('a bottom sheet does not hide it', (tester) async {
      final navigator = await pumpApp(tester);
      unawaited(
        showModalBottomSheet<void>(
          context: navigator.currentContext!,
          builder: (_) => const Text('sheet'),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isTrue);
    });

    testWidgets('a full-screen route over a dialog still hides it', (
      tester,
    ) async {
      final navigator = await pumpApp(tester);
      unawaited(
        showDialog<void>(
          context: navigator.currentContext!,
          builder: (_) => const Text('dialog'),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isFalse);
    });

    testWidgets('nested Navigator: pushes inside and outside both count', (
      tester,
    ) async {
      final root = GlobalKey<NavigatorState>();
      final nested = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          home: Navigator(
            key: nested,
            onGenerateRoute:
                (_) => MaterialPageRoute<void>(
                  builder:
                      (_) =>
                          VisibilityScope(selected: selected, child: probe()),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isTrue);

      unawaited(
        nested.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isFalse, reason: 'covered inside the nested one');

      nested.currentState!.pop();
      await tester.pumpAndSettle();
      expect(visible!.value, isTrue);

      unawaited(
        root.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      expect(visible!.value, isFalse, reason: 'the whole nested one covered');
    });

    testWidgets('flips after the frame, never while building', (tester) async {
      final navigator = await pumpApp(tester);
      final phases = <SchedulerPhase>[];
      visible!.addListener(
        () => phases.add(SchedulerBinding.instance.schedulerPhase),
      );

      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.pop();
      await tester.pumpAndSettle();

      expect(phases, hasLength(2));
      expect(phases, everyElement(isNot(SchedulerPhase.persistentCallbacks)));
    });
  });
}
