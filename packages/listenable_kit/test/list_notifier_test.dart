import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

void main() {
  group('ListNotifier', () {
    late ListNotifier<String> notifier;
    late int notifyCount;

    setUp(() {
      notifier = ListNotifier<String>();
      notifyCount = 0;
      notifier.addListener(() => notifyCount++);
    });

    test('add/insert work with a non-nullable element type', () {
      notifier.add('a');
      notifier.insert(0, 'b');
      expect(notifier.value, ['b', 'a']);
    });

    test('a bulk change notifies once', () {
      notifier.addAll(List.generate(100, (i) => '$i'));
      expect(notifyCount, 1);

      notifier.sort((a, b) => a.compareTo(b));
      expect(notifyCount, 2);

      notifier.removeWhere((e) => e.length > 1);
      expect(notifyCount, 3);

      notifier.clear();
      expect(notifyCount, 4);
    });

    test('no notification when nothing changes', () {
      notifier.addAll(['a', 'b']);
      notifyCount = 0;

      notifier[0] = 'a'; // same value
      notifier.addAll(const []); // empty bulk
      notifier.remove('zzz'); // not in the list
      notifier.removeWhere((e) => false);
      notifier.length = 2; // same length
      ListNotifier<String>()
          .clear(); // clear on an empty list (separate instance, not counted)
      notifier.clear();
      expect(notifyCount, 1); // only the final clear notifies
    });

    test('update notifies once', () {
      notifier.update((data) {
        data.addAll(['a', 'b', 'c']);
        data.removeAt(0);
        data.sort();
      });
      expect(notifyCount, 1);
      expect(notifier.value, ['b', 'c']);
    });

    test('value is a read-only view', () {
      notifier.add('a');
      expect(() => notifier.value.add('b'), throwsUnsupportedError);
    });

    test('takes an initial list', () {
      final n = ListNotifier<int>([3, 1, 2]);
      n.sort();
      expect(n.value, [1, 2, 3]);
    });

    test(
      'copies the initial list: isolated from it, and growable even if it was fixed-length',
      () {
        final source = [1, 2, 3];
        final n = ListNotifier<int>(source);
        source.add(4); // changing the original doesn't affect the notifier
        expect(n.value, [1, 2, 3]);

        final fixed = List<int>.filled(2, 0, growable: false);
        expect(() => ListNotifier<int>(fixed).add(1), returnsNormally);
      },
    );

    test('replaceAll notifies once', () {
      notifier.addAll(['a', 'b']);
      notifyCount = 0;
      notifier.replaceAll(['x', 'y', 'z']);
      expect(notifier.value, ['x', 'y', 'z']);
      expect(notifyCount, 1);
    });

    test('setRange/fillRange notify only for a non-empty range', () {
      notifier.addAll(['a', 'b', 'c']);
      notifyCount = 0;
      notifier.setRange(1, 1, const []);
      notifier.fillRange(
        2,
        2,
        'z',
      ); // empty range; without fill a plain List would throw a null cast first
      expect(notifyCount, 0);

      notifier.setRange(0, 1, ['x']);
      notifier.fillRange(1, 2, 'y');
      expect(notifier.value, ['x', 'y', 'c']);
      expect(notifyCount, 2);
    });

    test('read-only shortcuts behave like List', () {
      notifier.addAll(['a', 'b', 'a']);
      expect(notifier.indexOf('a'), 0);
      expect(notifier.indexOf('a', 1), 2);
      expect(notifier.indexOf('a', -5), 0); // a negative start counts as 0
      expect(
        notifier.indexOf(42),
        -1,
      ); // a value of another type gives -1, no error
      expect(notifier.contains('b'), isTrue);
      expect(notifier.toList(), ['a', 'b', 'a']);
      expect(notifier.sublist(1), ['b', 'a']);
      expect(notifier.getRange(0, 2), ['a', 'b']);
      expect([for (final e in notifier) e], ['a', 'b', 'a']);
    });
  });
}
