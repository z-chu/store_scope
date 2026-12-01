import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

/// Exposes hasListeners, to check that sources are listened to only while
/// the computed value has listeners.
class SpySource<T> extends ValueNotifier<T> {
  SpySource(super.value);

  bool get hasAnyListeners => hasListeners;
}

void main() {
  group('laziness and caching', () {
    test('does not compute on creation, only on the first read', () {
      var computeCount = 0;
      final source = ValueNotifier<int>(2);
      final computed = ComputedNotifier<int, int>(
        source: source,
        compute: (v) {
          computeCount++;
          return v * 2;
        },
      );

      // lazy: not read yet, so compute was not called
      expect(computeCount, 0);

      expect(computed.value, 4);
      expect(computeCount, 1);
    });

    test(
      'without listeners: rereading an unchanged source does not recompute; a changed one does',
      () {
        var computeCount = 0;
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) {
            computeCount++;
            return v + 10;
          },
        );

        expect(computed.value, 11);
        expect(computed.value, 11);
        expect(computed.value, 11);
        // source unchanged: computed once for several reads
        expect(computeCount, 1);

        source.value = 5;
        expect(computed.value, 15);
        expect(computeCount, 2);
      },
    );

    test('with listeners: rereading uses the cache', () {
      var computeCount = 0;
      final source = ValueNotifier<int>(3);
      final computed = ComputedNotifier<int, int>(
        source: source,
        compute: (v) {
          computeCount++;
          return v * v;
        },
      );

      computed.addListener(() {});
      // computed once on addListener
      expect(computeCount, 1);

      expect(computed.value, 9);
      expect(computed.value, 9);
      // with listeners, reads come from the cache
      expect(computeCount, 1);
    });
  });

  group('recomputing on source changes', () {
    test(
      'with listeners: a source change recomputes and notifies synchronously',
      () {
        final source = ValueNotifier<int>(0);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v * 2,
        );

        // read once to fill the cache first
        expect(computed.value, 0);

        final received = <int>[];
        computed.addListener(() => received.add(computed.value));

        source.value = 5;
        source.value = 7;

        expect(received, [10, 14]);
        expect(computed.value, 14);
      },
    );

    test('de-duplicates: no notification when the result is unchanged', () {
      final source = ValueNotifier<int>(4);
      final computed = ComputedNotifier<int, int>(
        source: source,
        compute: (v) => v ~/ 2, // 4 and 5 both give 2
      );

      var notifyCount = 0;
      computed.addListener(() => notifyCount++);
      expect(computed.value, 2);
      notifyCount = 0;

      source.value = 5; // still 2
      expect(notifyCount, 0);

      source.value = 6; // now 3
      expect(notifyCount, 1);
      expect(computed.value, 3);
    });

    test(
      'invalidate with listeners recomputes now and notifies even if unchanged',
      () {
        var computeCount = 0;
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) {
            computeCount++;
            return v * 2;
          },
        );

        var notifyCount = 0;
        computed.addListener(() => notifyCount++);
        expect(computeCount, 1);
        notifyCount = 0;

        computed.invalidate();
        // recomputed once
        expect(computeCount, 2);
        // invalidate clears the cache, so even an unchanged result
        // notifies once
        expect(notifyCount, 1);
      },
    );

    test(
      'invalidate without listeners only marks it dirty; the next read recomputes',
      () {
        var computeCount = 0;
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) {
            computeCount++;
            return v;
          },
        );

        expect(computed.value, 1);
        expect(computeCount, 1);

        computed.invalidate();
        // no listeners: not recomputed yet
        expect(computeCount, 1);

        expect(computed.value, 1);
        expect(computeCount, 2);
      },
    );
  });

  group('several sources', () {
    test(
      'ComputedNotifier2: a change in either source recomputes and notifies',
      () {
        final a = ValueNotifier<int>(1);
        final b = ValueNotifier<int>(10);
        final sum = ComputedNotifier2<int, int, int>(
          source1: a,
          source2: b,
          compute: (x, y) => x + y,
        );

        // read once to fill the cache first
        expect(sum.value, 11);

        final received = <int>[];
        sum.addListener(() => received.add(sum.value));

        a.value = 2;
        expect(sum.value, 12);
        b.value = 20;
        expect(sum.value, 22);

        expect(received, [12, 22]);
      },
    );

    test('ComputedNotifier3: three sources, de-duplicated too', () {
      final a = ValueNotifier<int>(1);
      final b = ValueNotifier<int>(2);
      final c = ValueNotifier<int>(3);
      final joined = ComputedNotifier3<String, int, int, int>(
        source1: a,
        source2: b,
        source3: c,
        compute: (x, y, z) => '$x-$y-$z',
      );

      var notifyCount = 0;
      joined.addListener(() => notifyCount++);
      expect(joined.value, '1-2-3');
      notifyCount = 0;

      c.value = 9;
      expect(joined.value, '1-2-9');
      expect(notifyCount, 1);

      // setting the same value: the ValueNotifier doesn't notify, nothing changes
      a.value = 1;
      expect(notifyCount, 1);
    });

    test('computed / computed2 extensions match the constructors', () {
      final a = ValueNotifier<int>(3);
      final b = ValueNotifier<int>(4);

      final doubled = a.computed((v) => v * 2);
      expect(doubled, isA<ComputedNotifier<int, int>>());
      expect(doubled.value, 6);

      final product = a.computed2(b, (x, y) => x * y);
      expect(product, isA<ComputedNotifier2<int, int, int>>());
      expect(product.value, 12);

      final received = <int>[];
      product.addListener(() => received.add(product.value));
      b.value = 5;
      expect(received, [15]);
    });
  });

  group('listeners and source subscriptions', () {
    test(
      'listens to the source from the first listener until the last is removed',
      () {
        final source = SpySource<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v,
        );

        // no listeners yet: not listening to the source
        expect(source.hasAnyListeners, isFalse);

        void listener1() {}
        void listener2() {}

        computed.addListener(listener1);
        expect(source.hasAnyListeners, isTrue);

        computed.addListener(listener2);
        computed.removeListener(listener1);
        // a listener remains: still listening
        expect(source.hasAnyListeners, isTrue);

        computed.removeListener(listener2);
        // last listener removed: stops listening
        expect(source.hasAnyListeners, isFalse);
      },
    );

    test(
      'remaining listeners keep being notified after others are removed',
      () {
        final source = ValueNotifier<int>(0);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v,
        );

        var count1 = 0;
        var count2 = 0;
        void listener1() => count1++;
        void listener2() => count2++;

        computed.addListener(listener1);
        computed.addListener(listener2);
        count1 = 0;
        count2 = 0;

        source.value = 1;
        expect(count1, 1);
        expect(count2, 1);

        computed.removeListener(listener1);
        source.value = 2;
        expect(count1, 1); // removed: no more notifications
        expect(count2, 2);
      },
    );

    test(
      'first listener before any read: fills the cache quietly, no synchronous callback',
      () {
        // An older version notified the first listener synchronously inside
        // addListener, which listeners don't expect. Now the cache is filled
        // quietly: the value is ready, but nobody is notified.
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v,
        );

        var notifyCount = 0;
        computed.addListener(() => notifyCount++);
        expect(notifyCount, 0); // addListener doesn't call back
        expect(
          computed.value,
          1,
        ); // but the cache is filled, so reading doesn't recompute

        source.value = 2; // later changes notify as usual
        expect(notifyCount, 1);
        expect(computed.value, 2);
      },
    );

    test(
      'first listener after a read, source unchanged: no immediate notification',
      () {
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v,
        );

        expect(computed.value, 1); // compute once, filling the cache

        var notifyCount = 0;
        computed.addListener(() => notifyCount++);
        // cached and the source unchanged: addListener neither recomputes nor notifies
        expect(notifyCount, 0);
      },
    );
  });

  group('dispose', () {
    test(
      'after dispose: no notifications, no longer listening to the source',
      () {
        final source = SpySource<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v,
        );

        var notifyCount = 0;
        computed.addListener(() => notifyCount++);
        notifyCount = 0;

        computed.dispose();
        // dispose stops listening to the source
        expect(source.hasAnyListeners, isFalse);

        source.value = 99;
        expect(notifyCount, 0);
      },
    );

    test(
      'reading value after dispose works: cached if unchanged, recomputed without notifying if changed',
      () {
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) => v * 2,
        );

        expect(computed.value, 2);
        computed.dispose();

        // source unchanged: from the cache
        expect(computed.value, 2);

        // An older version notified here, and notifying a disposed
        // ChangeNotifier throws a FlutterError in debug mode. Now it
        // recomputes without notifying.
        source.value = 5;
        expect(computed.value, 10);
      },
    );
  });

  group('errors', () {
    test(
      'compute throws: reading value throws; it recovers once compute succeeds',
      () {
        var shouldThrow = true;
        var computeCount = 0;
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<int, int>(
          source: source,
          compute: (v) {
            computeCount++;
            if (shouldThrow) throw StateError('compute failed');
            return v * 2;
          },
        );

        expect(() => computed.value, throwsStateError);
        expect(computeCount, 1);

        // nothing was cached, so the next read retries
        shouldThrow = false;
        expect(computed.value, 2);
        expect(computeCount, 2);
      },
    );
  });

  group('updateShouldNotify', () {
    test(
      'defaults to !=: a new List with the same contents still notifies',
      () {
        final source = ValueNotifier<int>(1);
        final computed = ComputedNotifier<List<int>, int>(
          source: source,
          compute: (v) => [v % 2],
        );

        var notifyCount = 0;
        computed.addListener(() => notifyCount++);

        source.value = 3; // [1] → [1]: same contents, new instance → notifies
        expect(notifyCount, 1);
      },
    );

    test('with listEquals: notifies only when the contents change', () {
      final source = ValueNotifier<int>(1);
      final computed = ComputedNotifier<List<int>, int>(
        source: source,
        compute: (v) => [v % 2],
        updateShouldNotify: (prev, next) => !listEquals(prev, next),
      );

      var notifyCount = 0;
      computed.addListener(() => notifyCount++);

      source.value = 3; // [1] → [1]: same contents → no notification
      expect(notifyCount, 0);
      expect(computed.value, [1]); // the cache is still refreshed

      source.value = 4; // [1] → [0]: changed → notifies
      expect(notifyCount, 1);
      expect(computed.value, [0]);
    });

    test('computed2 passes updateShouldNotify through', () {
      final a = ValueNotifier<int>(1);
      final b = ValueNotifier<int>(2);
      final computed = a.computed2(
        b,
        (x, y) => [(x + y) % 2], // 1+2 → [1]
        updateShouldNotify: (prev, next) => !listEquals(prev, next),
      );

      var notifyCount = 0;
      computed.addListener(() => notifyCount++);

      a.value = 3; // (3+2)%2 → [1]: same → no notification
      b.value = 4; // (3+4)%2 → [1]: same → no notification
      expect(notifyCount, 0);
      expect(computed.value, [1]);

      b.value = 5; // (3+5)%2 → [0]: changed → notifies
      expect(notifyCount, 1);
      expect(computed.value, [0]);
    });
  });

  group('arity 2…10 and record shorthand', () {
    test('ComputedNotifier10 recomputes when the last source changes', () {
      final sources = List.generate(10, (i) => ValueNotifier<int>(i));
      final sum = ComputedNotifier10<
        int,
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
        source1: sources[0],
        source2: sources[1],
        source3: sources[2],
        source4: sources[3],
        source5: sources[4],
        source6: sources[5],
        source7: sources[6],
        source8: sources[7],
        source9: sources[8],
        source10: sources[9],
        compute:
            (a, b, c, d, e, f, g, h, i, j) =>
                a + b + c + d + e + f + g + h + i + j,
      );
      final received = <int>[];
      sum.addListener(() => received.add(sum.value));
      expect(sum.value, 45);

      sources[9].value = 100;
      expect(received, [136]);
    });

    test('computed10 extension passes every source in order', () {
      final s = List.generate(10, (i) => ValueNotifier<String>('$i'));
      final joined = s[0].computed10(
        s[1],
        s[2],
        s[3],
        s[4],
        s[5],
        s[6],
        s[7],
        s[8],
        s[9],
        (a, b, c, d, e, f, g, h, i, j) => '$a$b$c$d$e$f$g$h$i$j',
      );
      expect(joined.value, '0123456789');
    });

    test('(a, b).computed builds a ComputedNotifier2', () {
      final a = ValueNotifier<int>(2);
      final b = ValueNotifier<String>('x');
      final computed = (a, b).computed((n, s) => s * n);
      expect(computed, isA<ComputedNotifier2<String, int, String>>());
      expect(computed.value, 'xx');

      final received = <String>[];
      computed.addListener(() => received.add(computed.value));
      b.value = 'y';
      a.value = 3;
      expect(received, ['yy', 'yyy']);
    });

    test('record shorthand passes updateShouldNotify', () {
      final a = ValueNotifier<int>(1);
      final b = ValueNotifier<int>(1);
      final computed = (a, b).computed(
        (x, y) => [x, y].where((v) => v > 0).toList(),
        updateShouldNotify: (prev, next) => !listEquals(prev, next),
      );
      var notified = 0;
      computed.addListener(() => notified++);

      a.value = 2;
      expect(notified, 1);
      a.value = 2; // same value: the source doesn't notify
      b.value = 1; // same value
      expect(notified, 1);
    });

    test('(a, …, j).computed with ten sources', () {
      final s = List.generate(10, (i) => ValueNotifier<int>(1));
      final product = (
        s[0],
        s[1],
        s[2],
        s[3],
        s[4],
        s[5],
        s[6],
        s[7],
        s[8],
        s[9],
      ).computed(
        (a, b, c, d, e, f, g, h, i, j) => a * b * c * d * e * f * g * h * i * j,
      );
      expect(product, isA<ComputedNotifier10>());
      s[4].value = 7;
      expect(product.value, 7);
    });
  });
}
