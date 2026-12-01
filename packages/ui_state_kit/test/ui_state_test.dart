import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_state_kit/ui_state_kit.dart';

void main() {
  group('state checks and values', () {
    test(
      'hasValue: always for UiSuccess; for UiLoading/UiFailure, only with a fallback',
      () {
        expect(const UiInitial<int>().hasValue, false);
        expect(const UiSuccess(1).hasValue, true);
        expect(const UiLoading<int>().hasValue, false);
        expect(const UiLoading<int>(fallback: 1).hasValue, true);
        expect(UiFailure<int>(Exception()).hasValue, false);
        expect(UiFailure<int>(Exception(), fallback: 1).hasValue, true);
      },
    );

    test('isRefreshing is true only for loading with a fallback', () {
      expect(const UiLoading<int>(fallback: 1).isRefreshing, true);
      expect(const UiLoading<int>().isRefreshing, false);
      expect(UiFailure<int>(Exception(), fallback: 1).isRefreshing, false);
    });

    test('requireValue uses the same rule as hasValue: a fallback counts', () {
      expect(const UiSuccess(1).requireValue, 1);
      expect(const UiLoading<int>(fallback: 2).requireValue, 2);
      expect(UiFailure<int>(Exception(), fallback: 3).requireValue, 3);
      expect(() => const UiInitial<int>().requireValue, throwsStateError);
      expect(() => const UiLoading<int>().requireValue, throwsStateError);
      expect(() => UiFailure<int>(Exception()).requireValue, throwsStateError);
    });

    test('valueOrFallback: the success value first, then the fallback', () {
      expect(const UiSuccess(1).valueOrFallback, 1);
      expect(const UiLoading<int>(fallback: 2).valueOrFallback, 2);
      expect(const UiInitial<int>().valueOrFallback, null);
    });
  });

  group('==: compares data, never callbacks', () {
    test('UiLoading equality ignores canceler', () {
      expect(
        UiLoading<int>(fallback: 1, canceler: () {}),
        UiLoading<int>(fallback: 1, canceler: () {}),
      );
      expect(
        const UiLoading<int>(fallback: 1),
        isNot(const UiLoading<int>(fallback: 2)),
      );
    });

    test('UiFailure equality ignores retry and stackTrace', () {
      expect(
        UiFailure<int>('err', retry: () {}),
        UiFailure<int>('err', retry: () {}),
      );
      expect(const UiFailure<int>('err'), isNot(const UiFailure<int>('other')));
      expect(
        const UiFailure<int>('err', fallback: 1),
        isNot(const UiFailure<int>('err', fallback: 2)),
      );
    });

    test(
      'UiInitial is equal per T; UiSuccess compares by identity (no deep equality on purpose)',
      () {
        expect(const UiInitial<int>(), const UiInitial<int>());
        const s = UiSuccess([1, 2]);
        expect(s, s);
        expect(const UiSuccess([1, 2]), isNot(const UiSuccess([3])));
      },
    );
  });

  group('mapValue', () {
    test('keeps the state and its fields, transforms the data', () {
      expect(
        const UiInitial<int>().mapValue((v) => '$v'),
        const UiInitial<String>(),
      );
      expect(const UiSuccess(1).mapValue((v) => '$v').value, '1');

      final loading = UiLoading<int>(
        fallback: 2,
        canceler: () {},
      ).mapValue((v) => '$v');
      expect(loading, isA<UiLoading<String>>());
      expect(loading.fallback, '2');
      expect((loading as UiLoading<String>).canceler, isNotNull);

      final st = StackTrace.current;
      void retry() {}
      final failure = UiFailure<int>(
        'err',
        stackTrace: st,
        retry: retry,
        fallback: 3,
      ).mapValue((v) => '$v');
      expect(failure, isA<UiFailure<String>>());
      failure as UiFailure<String>;
      expect(failure.error, 'err');
      expect(failure.stackTrace, same(st));
      expect(failure.retry, same(retry));
      expect(failure.fallback, '3');
    });

    test('transform is never called with null when there is no fallback', () {
      final mapped = const UiLoading<int>().mapValue(
        (v) => fail('should not be called'),
      );
      expect(mapped.fallback, null);
    });
  });

  group('updateIfEmpty', () {
    test('uses hasValue: a fallback counts as data, so no update', () {
      final n = ValueNotifier<UiState<int>>(const UiInitial<int>());
      n.updateIfEmpty(() => const UiSuccess(1));
      expect(n.value, const UiSuccess(1)); // empty → updated

      n.value = const UiLoading<int>(fallback: 9);
      n.updateIfEmpty(() => const UiSuccess(2));
      expect(
        n.value,
        const UiLoading<int>(fallback: 9),
      ); // has a fallback → unchanged
      n.dispose();
    });
  });
}
