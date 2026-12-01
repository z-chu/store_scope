import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ui_state_kit/ui_state_kit.dart';

/// Stands in for a cancellation error (e.g. DioException.cancel in a real app).
class _CancelError implements Exception {}

/// UiSuccess has no == (identity only), so assert on type and value.
void expectSuccess(UiState<int> state, int value) {
  expect(state, isA<UiSuccess<int>>());
  expect(state.value, value);
}

void main() {
  setUp(() {
    UiStateNotifier.onErrorObserver = null;
    UiStateNotifier.cancellationTest = (e) => e is _CancelError;
  });

  tearDown(() {
    UiStateNotifier.onErrorObserver = null;
    UiStateNotifier.cancellationTest = null;
  });

  group('run', () {
    test('success: Initial → Loading (with canceler) → Success', () async {
      final n = UiStateNotifier<int>();
      final states = <UiState<int>>[];
      n.addListener(() => states.add(n.value));

      final future = n.run(() async => 42);
      expect(n.value, isA<UiLoading<int>>());
      expect((n.value as UiLoading<int>).canceler, isNotNull);
      await future;

      expectSuccess(n.value, 42);
      expect(states, hasLength(2));
      expect(states[0], const UiLoading<int>());
      expectSuccess(states[1], 42);
      n.dispose();
    });

    test(
      'failure: UiFailure with stackTrace and fallback, reported once',
      () async {
        Object? observed;
        UiStateNotifier.onErrorObserver = (e, st) => observed = e;
        final n = UiStateNotifier<int>(const UiSuccess(1));

        final err = Exception('boom');
        await n.run(() async => throw err);

        final failure = n.value as UiFailure<int>;
        expect(failure.error, same(err));
        expect(failure.stackTrace, isNotNull);
        expect(failure.fallback, 1); // keepValue keeps the old data by default
        expect(observed, same(err));
        n.dispose();
      },
    );

    test(
      'keepValue: refresh carries the old data by default; false drops it',
      () async {
        final n = UiStateNotifier<int>(const UiSuccess(1));

        final f1 = n.run(() async => 2);
        expect(n.value, const UiLoading<int>(fallback: 1));
        await f1;

        final f2 = n.run(() async => 3, keepValue: false);
        expect(n.value, const UiLoading<int>());
        await f2;
        n.dispose();
      },
    );

    test(
      'retry is wired up: re-runs the same task and keeps the fallback',
      () async {
        final n = UiStateNotifier<int>(const UiSuccess(1));
        var attempt = 0;
        await n.run(() async {
          attempt++;
          if (attempt == 1) throw Exception('first');
          return 99;
        });

        final failure = n.value as UiFailure<int>;
        expect(failure.fallback, 1);
        failure.retry!();
        expect(
          n.value,
          const UiLoading<int>(fallback: 1),
        ); // the fallback survives the retry
        await pumpEventQueue();
        expectSuccess(n.value, 99);
        n.dispose();
      },
    );
  });

  group('races', () {
    test(
      'an older run landing late is discarded and does not overwrite the newer run',
      () async {
        final n = UiStateNotifier<int>();
        final slow = Completer<int>();
        final fast = Completer<int>();

        final run1 = n.run(() => slow.future);
        final run2 = n.run(() => fast.future);

        fast.complete(2);
        await run2;
        expectSuccess(n.value, 2);

        slow.complete(1); // the old response lands late
        await run1;
        expectSuccess(n.value, 2); // not overwritten
        n.dispose();
      },
    );

    test(
      'a new run cancels the request in flight (onCancel is called)',
      () async {
        final n = UiStateNotifier<int>();
        var canceled = 0;
        final never = Completer<int>();

        final run1 = n.run(() => never.future, onCancel: () => canceled++);
        final run2 = n.run(() async => 2);
        expect(canceled, 1);
        await run2;
        expectSuccess(n.value, 2);

        never.completeError(
          _CancelError(),
        ); // the cancelled request ends with a cancellation error
        await run1;
        expectSuccess(n.value, 2); // discarded, no UiFailure
        n.dispose();
      },
    );

    test(
      'push wins over polling: cancels and discards the run in flight',
      () async {
        final n = UiStateNotifier<int>();
        var canceled = 0;
        final slow = Completer<int>();

        final run1 = n.run(() => slow.future, onCancel: () => canceled++);
        n.push(7);
        expect(canceled, 1);
        expectSuccess(n.value, 7);

        slow.complete(1); // the old REST response lands late
        await run1;
        expectSuccess(n.value, 7); // does not jump back
        n.dispose();
      },
    );
  });

  group('cancel', () {
    test(
      'with a fallback: rolls back to UiSuccess(fallback) and calls onCancel',
      () async {
        final n = UiStateNotifier<int>(const UiSuccess(1));
        var canceled = 0;
        final never = Completer<int>();

        final run1 = n.run(() => never.future, onCancel: () => canceled++);
        (n.value as UiLoading<int>)
            .cancel(); // the UI cancels through the state

        expect(canceled, 1);
        expectSuccess(n.value, 1); // old data restored

        never.completeError(_CancelError());
        await run1;
        expectSuccess(n.value, 1);
        n.dispose();
      },
    );

    test(
      'without a fallback: rolls back to UiInitial; a no-op when not loading',
      () async {
        final n = UiStateNotifier<int>();
        final never = Completer<int>();
        final run1 = n.run(() => never.future, keepValue: false);

        n.cancel();
        expect(n.value, const UiInitial<int>());

        n.cancel(); // no-op
        expect(n.value, const UiInitial<int>());

        never.complete(1);
        await run1;
        expect(n.value, const UiInitial<int>()); // result discarded
        n.dispose();
      },
    );

    test(
      'a cancel from elsewhere (not via cancel()) also rolls back, is not stuck loading, and is not reported',
      () async {
        Object? observed;
        UiStateNotifier.onErrorObserver = (e, st) => observed = e;
        final n = UiStateNotifier<int>(const UiSuccess(1));

        await n.run(
          () async => throw _CancelError(),
        ); // e.g. the token was cancelled directly

        expectSuccess(
          n.value,
          1,
        ); // back to the fallback, not stuck in UiLoading
        expect(observed, isNull);
        n.dispose();
      },
    );
  });

  group('reset', () {
    test(
      'always goes back to UiInitial, clearing UiFailure and UiSuccess',
      () async {
        final n = UiStateNotifier<int>(const UiSuccess(1));
        n.reset();
        expect(n.value, const UiInitial<int>());

        await n.run(() async => throw Exception('boom'));
        expect(n.value, isA<UiFailure<int>>());
        n.reset();
        expect(n.value, const UiInitial<int>());
        n.dispose();
      },
    );

    test(
      'reset while loading calls onCancel and discards the pending result',
      () async {
        final n = UiStateNotifier<int>();
        var canceled = 0;
        final slow = Completer<int>();

        final run1 = n.run(() => slow.future, onCancel: () => canceled++);
        n.reset();
        expect(canceled, 1);
        expect(n.value, const UiInitial<int>());

        slow.complete(1); // the old result lands late
        await run1;
        expect(n.value, const UiInitial<int>()); // not overwritten
        n.dispose();
      },
    );
  });

  group('dispose', () {
    test(
      'a request landing after dispose is discarded and does not touch the disposed notifier',
      () async {
        final n = UiStateNotifier<int>();
        var canceled = 0;
        final slow = Completer<int>();

        final run1 = n.run(() => slow.future, onCancel: () => canceled++);
        n.dispose();
        expect(canceled, 1); // dispose cancels the request too

        slow.complete(1);
        await run1; // passes if it doesn't throw 'used after being disposed'
      },
    );
  });
}
