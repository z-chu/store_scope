import 'package:flutter/foundation.dart';

import 'ui_state.dart';

/// A [ValueNotifier] of [UiState] that runs async requests for you: it sets
/// loading, success and failure, wires up cancel and retry, and drops results
/// that arrive out of order.
///
/// Because it *is* a `ValueNotifier<UiState<T>>`, anything that listens to a
/// `ValueListenable` works with it unchanged.
///
/// **Change the state only through [run], [push], [cancel] and [reset].**
/// Don't assign [value] directly: the inherited setter doesn't invalidate the
/// request in flight, so whatever you assign is overwritten as soon as that
/// request lands.
class UiStateNotifier<T> extends ValueNotifier<UiState<T>> {
  UiStateNotifier([UiState<T>? initial]) : super(initial ?? UiInitial<T>());

  /// Called with every failure that ends up in a [UiFailure]. Wire it once at
  /// app start:
  ///
  /// ```dart
  /// UiStateNotifier.onErrorObserver = (e, st) => logger.e(e, stackTrace: st);
  /// ```
  static void Function(Object error, StackTrace stackTrace)? onErrorObserver;

  /// Decides whether an error means "the request was cancelled". Matching
  /// errors end [run] quietly instead of producing a [UiFailure]. Wire it once
  /// at app start, for example with dio:
  ///
  /// ```dart
  /// UiStateNotifier.cancellationTest =
  ///     (e) => e is DioException && e.type == DioExceptionType.cancel;
  /// ```
  static bool Function(Object error)? cancellationTest;

  int _epoch = 0;

  /// How to cancel the request in flight (e.g. `() => cancelToken.cancel()`).
  VoidCallback? _onCancel;

  /// Runs [task] and moves the state through loading to success or failure.
  ///
  /// - Sets [UiLoading]. With [keepValue] (the default) the current data is
  ///   carried as its fallback, so a refresh doesn't flash an empty screen.
  ///   [UiLoading.canceler] is wired to [cancel].
  /// - Cancels the previous request in flight, if it can be cancelled.
  /// - On success sets [UiSuccess]; on failure sets [UiFailure] with the stack
  ///   trace, a ready-made `retry`, and the fallback.
  /// - Last started wins: if another [run], [push], [cancel] or [reset]
  ///   happens before [task] completes, its result is discarded. A slow old
  ///   response can never overwrite newer data.
  ///
  /// [onCancel] tells the notifier how to cancel this task. `retry` reuses it
  /// as is, so create cancel tokens *inside* [task], not once at the call
  /// site.
  Future<void> run(
    Future<T> Function() task, {
    bool keepValue = true,
    VoidCallback? onCancel,
  }) async {
    final epoch = ++_epoch;
    _onCancel?.call(); // cancel the previous request in flight
    _onCancel = onCancel;
    value = UiLoading<T>(
      fallback: keepValue ? value.valueOrFallback : null,
      canceler: cancel,
    );
    try {
      final result = await task();
      if (epoch != _epoch) return; // superseded: discard
      _onCancel = null;
      value = UiSuccess<T>(result);
    } catch (e, st) {
      if (epoch != _epoch) return;
      _onCancel = null;
      if (cancellationTest?.call(e) ?? false) {
        // The cancel didn't come through cancel() or a newer run (those bump
        // the epoch) — e.g. someone cancelled the token directly. Roll back
        // anyway, or the state would be stuck in UiLoading forever.
        _rollbackFromLoading();
        return;
      }
      onErrorObserver?.call(e, st);
      value = UiFailure<T>(
        e,
        stackTrace: st,
        retry: () => run(task, keepValue: keepValue, onCancel: onCancel),
        fallback: keepValue ? value.valueOrFallback : null,
      );
    }
  }

  /// Cancels the load in flight; [UiLoading.canceler] points here.
  ///
  /// 1. Calls the `onCancel` given to [run] (e.g. `CancelToken.cancel`).
  /// 2. Discards the pending result, so tasks that can't really be cancelled
  ///    are safe too — the state never gets stuck in [UiLoading].
  /// 3. Rolls back: to `UiSuccess(fallback)` if there was previous data,
  ///    otherwise to [UiInitial].
  ///
  /// Does nothing unless the state is [UiLoading]. A cancellation error thrown
  /// by the task never becomes a [UiFailure]: cancels made here are caught by
  /// step 2, cancels made elsewhere by [cancellationTest].
  void cancel() {
    if (!value.isLoading) return;
    _epoch++;
    _onCancel?.call();
    _onCancel = null;
    _rollbackFromLoading();
  }

  /// Goes back to [UiInitial], cancelling and discarding any request in
  /// flight.
  ///
  /// Unlike [cancel], it always resets — even with previous data, and in any
  /// state. Use it to clear a leftover [UiFailure] (e.g. a "load more" retry
  /// bar).
  void reset() {
    _epoch++;
    _onCancel?.call();
    _onCancel = null;
    value = UiInitial<T>();
  }

  void _rollbackFromLoading() {
    final prev = value.fallback;
    value = prev != null ? UiSuccess<T>(prev) : UiInitial<T>();
  }

  /// Sets fresh data directly (e.g. from a WebSocket push), cancelling and
  /// discarding any request in flight. Pushed data wins over polling: an older
  /// REST response can't land on top of it.
  void push(T newValue) {
    _epoch++;
    _onCancel?.call();
    _onCancel = null;
    value = UiSuccess<T>(newValue);
  }

  /// Requests often land after dispose (the user leaves the page while the
  /// request is still in flight). Their results are discarded here, and the
  /// request is cancelled if possible.
  @override
  void dispose() {
    _epoch++;
    _onCancel?.call();
    _onCancel = null;
    super.dispose();
  }
}
