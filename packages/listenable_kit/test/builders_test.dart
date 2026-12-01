import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

/// Exposes [hasListeners] so tests can check a source was let go.
class _Source<T> extends ValueNotifier<T> {
  _Source(super.value);

  bool get listened => hasListeners;
}

void main() {
  group('GatedValueListenableBuilder', () {
    testWidgets('rebuilds with the current value', (tester) async {
      final a = ValueNotifier(1);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GatedValueListenableBuilder<int>(
            valueListenable: a,
            builder: (context, n, child) => Text('$n'),
          ),
        ),
      );
      expect(find.text('1'), findsOneWidget);

      a.value = 2;
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('passes child through', (tester) async {
      final a = ValueNotifier(1);
      const child = SizedBox(key: Key('child'));
      Widget? received;
      await tester.pumpWidget(
        GatedValueListenableBuilder<int>(
          valueListenable: a,
          child: child,
          builder: (context, _, c) => received = c ?? const SizedBox(),
        ),
      );
      expect(received, same(child));
    });

    testWidgets('switching to a new listenable listens to it instead', (
      tester,
    ) async {
      final old = _Source(1);
      final next = _Source(5);
      Widget build(ValueListenable<int> source) => Directionality(
        textDirection: TextDirection.ltr,
        child: GatedValueListenableBuilder<int>(
          valueListenable: source,
          builder: (_, n, _) => Text('$n'),
        ),
      );
      await tester.pumpWidget(build(old));
      await tester.pumpWidget(build(next));
      expect(find.text('5'), findsOneWidget);
      expect(old.listened, isFalse);
      expect(next.listened, isTrue);
    });
  });

  group('ValueListenableBuilder2 … 10', () {
    testWidgets('rebuilds when any source changes, with current values', (
      tester,
    ) async {
      final a = ValueNotifier(1);
      final b = ValueNotifier('x');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder2<int, String>(
            source1: a,
            source2: b,
            builder: (context, n, s, child) => Text('$n$s'),
          ),
        ),
      );
      expect(find.text('1x'), findsOneWidget);

      a.value = 2;
      await tester.pump();
      expect(find.text('2x'), findsOneWidget);

      b.value = 'y';
      await tester.pump();
      expect(find.text('2y'), findsOneWidget);
    });

    testWidgets('passes child through', (tester) async {
      final a = ValueNotifier(1);
      final b = ValueNotifier(2);
      const child = SizedBox(key: Key('child'));
      Widget? received;
      await tester.pumpWidget(
        ValueListenableBuilder2<int, int>(
          source1: a,
          source2: b,
          child: child,
          builder: (context, _, _, c) => received = c ?? const SizedBox(),
        ),
      );
      expect(received, same(child));
    });

    testWidgets('ValueListenableBuilder10 hands every value in order', (
      tester,
    ) async {
      final s = List.generate(10, (i) => ValueNotifier(i));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder10<
            int,
            int,
            int,
            int,
            int,
            int,
            int,
            int,
            int,
            int
          >(
            source1: s[0],
            source2: s[1],
            source3: s[2],
            source4: s[3],
            source5: s[4],
            source6: s[5],
            source7: s[6],
            source8: s[7],
            source9: s[8],
            source10: s[9],
            builder:
                (_, a, b, c, d, e, f, g, h, i, j, _) =>
                    Text('$a$b$c$d$e$f$g$h$i$j'),
          ),
        ),
      );
      expect(find.text('0123456789'), findsOneWidget);
      s[9].value = 0;
      await tester.pump();
      expect(find.text('0123456780'), findsOneWidget);
    });

    testWidgets('switching to a new source listens to it instead', (
      tester,
    ) async {
      final old = _Source(1);
      final next = _Source(5);
      final other = ValueNotifier(0);
      Widget build(ValueListenable<int> source) => Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder2<int, int>(
          source1: source,
          source2: other,
          builder: (_, n, _, _) => Text('$n'),
        ),
      );
      await tester.pumpWidget(build(old));
      await tester.pumpWidget(build(next));
      expect(find.text('5'), findsOneWidget);
      expect(old.listened, isFalse);
      expect(next.listened, isTrue);
    });
  });

  group('.build and record shorthand', () {
    testWidgets('listenable.build', (tester) async {
      final a = ValueNotifier(1);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: a.build((n) => Text('$n')),
        ),
      );
      a.value = 2;
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('listenable(builder) is the same as .build', (tester) async {
      final a = ValueNotifier(3);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: a((n) => Text('$n')),
        ),
      );
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('(a, b).build', (tester) async {
      final a = ValueNotifier(1);
      final b = ValueNotifier('x');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: (a, b).build((n, s) => Text('$n$s')),
        ),
      );
      b.value = 'z';
      await tester.pump();
      expect(find.text('1z'), findsOneWidget);
    });
  });

  group('gating', () {
    late _Source<int> source;
    late ValueNotifier<bool> selected;
    late int builds;

    setUp(() {
      source = _Source(0);
      selected = ValueNotifier(true);
      builds = 0;
    });

    Widget app(Widget Function() child) => Directionality(
      textDirection: TextDirection.ltr,
      child: VisibilityScope(
        selected: selected,
        child: Builder(builder: (_) => child()),
      ),
    );

    Widget counted(int n) {
      builds++;
      return Text('$n');
    }

    testWidgets('lets go of the source while hidden', (tester) async {
      await tester.pumpWidget(app(() => source.build(counted)));
      expect(source.listened, isTrue);

      selected.value = false;
      expect(source.listened, isFalse);

      selected.value = true;
      expect(source.listened, isTrue);
    });

    testWidgets('does not rebuild while hidden', (tester) async {
      await tester.pumpWidget(app(() => source.build(counted)));
      builds = 0;

      selected.value = false;
      await tester.pump();
      source.value = 1;
      source.value = 2;
      await tester.pump();
      expect(builds, 0);
      expect(find.text('0'), findsOneWidget, reason: 'keeps the old value');
    });

    testWidgets('rebuilds exactly once on becoming visible, with the latest '
        'value', (tester) async {
      await tester.pumpWidget(app(() => source.build(counted)));
      selected.value = false;
      source.value = 1;
      source.value = 9;
      builds = 0;

      selected.value = true;
      await tester.pump();
      expect(builds, 1);
      expect(find.text('9'), findsOneWidget);
    });

    testWidgets('rebuilds once on becoming visible even if nothing changed', (
      tester,
    ) async {
      await tester.pumpWidget(app(() => source.build(counted)));
      selected.value = false;
      await tester.pump();
      builds = 0;

      selected.value = true;
      await tester.pump();
      expect(builds, 1);
    });

    testWidgets('an upstream ComputedNotifier does not compute while hidden', (
      tester,
    ) async {
      var computes = 0;
      final derived = source.computed((n) {
        computes++;
        return n * 10;
      });
      await tester.pumpWidget(app(() => derived.build(counted)));
      selected.value = false;
      computes = 0;

      for (var i = 1; i <= 50; i++) {
        source.value = i;
      }
      expect(computes, 0);

      selected.value = true;
      await tester.pump();
      expect(computes, 1);
      expect(find.text('500'), findsOneWidget);
    });

    testWidgets('GatedValueListenableBuilder is gated the same way', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          () => GatedValueListenableBuilder<int>(
            valueListenable: source,
            builder: (_, n, _) => counted(n),
          ),
        ),
      );
      selected.value = false;
      expect(source.listened, isFalse);
      await tester.pump();
      builds = 0;

      source.value = 1;
      source.value = 8;
      await tester.pump();
      expect(builds, 0, reason: 'no rebuild while hidden');

      selected.value = true;
      await tester.pump();
      expect(source.listened, isTrue);
      expect(builds, 1, reason: 'one rebuild on becoming visible');
      expect(find.text('8'), findsOneWidget);
    });

    testWidgets('GatedValueListenableBuilder takes visible:', (tester) async {
      await tester.pumpWidget(
        app(
          () => GatedValueListenableBuilder<int>(
            valueListenable: source,
            visible: VisibilityScope.alwaysVisible,
            builder: (_, n, _) => counted(n),
          ),
        ),
      );
      selected.value = false;
      expect(source.listened, isTrue);
    });

    testWidgets('GatedValueListenableBuilder2 … are gated', (tester) async {
      final other = _Source(0);
      await tester.pumpWidget(
        app(
          () => GatedValueListenableBuilder2<int, int>(
            source1: source,
            source2: other,
            builder: (_, a, b, _) => counted(a + b),
          ),
        ),
      );
      selected.value = false;
      expect(source.listened, isFalse);
      expect(other.listened, isFalse);
      await tester.pump();
      builds = 0;

      other.value = 5;
      await tester.pump();
      expect(builds, 0, reason: 'no rebuild while hidden');

      selected.value = true;
      await tester.pump();
      expect(builds, 1, reason: 'one rebuild on becoming visible');
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('GatedValueListenableBuilder2 takes visible:', (tester) async {
      final other = _Source(0);
      await tester.pumpWidget(
        app(
          () => GatedValueListenableBuilder2<int, int>(
            source1: source,
            source2: other,
            visible: VisibilityScope.alwaysVisible,
            builder: (_, a, b, _) => counted(a + b),
          ),
        ),
      );
      selected.value = false;
      expect(source.listened, isTrue);
      expect(other.listened, isTrue);
    });

    testWidgets('(a, b).build is gated, like GatedValueListenableBuilder2', (
      tester,
    ) async {
      final other = _Source(0);
      await tester.pumpWidget(
        app(() => (source, other).build((a, b) => counted(a + b))),
      );
      expect(source.listened, isTrue);
      selected.value = false;
      expect(source.listened, isFalse);
      expect(other.listened, isFalse);
    });

    testWidgets('ValueListenableBuilder2 … are not gated: they keep listening '
        'and rebuilding while hidden, like Flutter\'s', (tester) async {
      final other = _Source(0);
      await tester.pumpWidget(
        app(
          () => ValueListenableBuilder2<int, int>(
            source1: source,
            source2: other,
            builder: (_, a, b, _) => counted(a + b),
          ),
        ),
      );
      selected.value = false;
      await tester.pump();
      expect(source.listened, isTrue);
      expect(other.listened, isTrue);
      builds = 0;

      other.value = 3;
      await tester.pump();
      expect(builds, 1, reason: 'rebuilds even though hidden');
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('visible: overrides the scope', (tester) async {
      final own = ValueNotifier(false);
      await tester.pumpWidget(app(() => source.build(counted, visible: own)));
      expect(source.listened, isFalse, reason: 'own gate is closed');

      own.value = true;
      expect(source.listened, isTrue);
      selected.value = false;
      expect(source.listened, isTrue, reason: 'the scope is ignored');
    });

    testWidgets('visible: alwaysVisible turns gating off', (tester) async {
      await tester.pumpWidget(
        app(
          () => source.build(counted, visible: VisibilityScope.alwaysVisible),
        ),
      );
      selected.value = false;
      expect(source.listened, isTrue);
    });

    testWidgets('outside any scope it behaves like ValueListenableBuilder', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: source.build(counted),
        ),
      );
      source.value = 4;
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('built while hidden: shows current values, does not listen', (
      tester,
    ) async {
      selected.value = false;
      source.value = 7;
      await tester.pumpWidget(app(() => source.build(counted)));
      expect(find.text('7'), findsOneWidget);
      expect(source.listened, isFalse);
    });

    testWidgets('dispose lets go of everything', (tester) async {
      await tester.pumpWidget(app(() => source.build(counted)));
      await tester.pumpWidget(const SizedBox());
      expect(source.listened, isFalse);
    });
  });

  group('.listen', () {
    test('calls back with each new value, not the current one', () {
      final a = ValueNotifier(0);
      final got = <int>[];
      final sub = a.listen(got.add);
      expect(got, isEmpty);

      a.value = 1;
      a.value = 2;
      expect(got, [1, 2]);
      sub.cancel();
    });

    test('cancel stops it and can be called twice', () {
      final a = _Source(0);
      final got = <int>[];
      final sub = a.listen(got.add);
      sub.cancel();
      sub.cancel();

      a.value = 1;
      expect(got, isEmpty);
      expect(a.listened, isFalse);
    });
  });
}
