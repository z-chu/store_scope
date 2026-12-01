import 'package:flutter/foundation.dart'
    show ChangeNotifier, ValueListenable, VoidCallback;

part 'computed_notifier_multi.dart';

/// The listening and caching shared by [ComputedNotifier] and
/// [ComputedNotifier2] … [ComputedNotifier10].
///
/// Lazy: it listens to its sources only while it has listeners itself. With
/// no listeners, reading [value] computes from the sources' current values
/// (and caches the result until a source changes).
abstract class BaseComputedNotifier<T> extends ChangeNotifier
    implements ValueListenable<T> {
  BaseComputedNotifier({this.updateShouldNotify});

  /// Decides whether a recomputed value counts as a change, i.e. whether to
  /// notify. Defaults to `prev != next`.
  ///
  /// Typical use: [computeValue] returns a new collection every time, so the
  /// default identity comparison always says "changed". Pass
  /// `(a, b) => !listEquals(a, b)` to notify only when the contents change.
  /// Not called for the first computation, which has no `prev`.
  final bool Function(T prev, T next)? updateShouldNotify;

  bool _isListening = false;
  T? _lastComputedValue;
  bool _hasComputedValue = false;
  bool _disposed = false;

  /// Whether any source's value differs from the one last computed with.
  bool hasSourceChanged();

  /// Computes a new value from the sources' current values.
  T computeValue();

  /// Starts listening to every source.
  void startSourceListening();

  /// Stops listening to every source.
  void stopSourceListening();

  @override
  T get value {
    if (hasListeners) {
      if (!_hasComputedValue) {
        _updateComputedValue();
      }
      return _lastComputedValue as T;
    }

    if (!_hasComputedValue || hasSourceChanged()) {
      _updateComputedValue();
    }

    return _lastComputedValue as T;
  }

  void _updateComputedValue() {
    final oldValue = _lastComputedValue;
    final hasComputedValue = _hasComputedValue;

    _lastComputedValue = computeValue();
    _hasComputedValue = true;

    final shouldNotify = updateShouldNotify;
    final changed =
        !hasComputedValue ||
        (shouldNotify != null
            ? shouldNotify(oldValue as T, _lastComputedValue as T)
            : oldValue != _lastComputedValue);

    // value may still be read after dispose (a lazy recompute after a source
    // changed): compute it, but don't notify — notifying a disposed
    // ChangeNotifier asserts in debug mode.
    if (!_disposed && changed) {
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    // A listener may remove itself during this round of notifications;
    // ChangeNotifier only compacts its list afterwards, so the check in
    // removeListener misses it. Catch it here.
    if (!_disposed && _isListening && !hasListeners) {
      _stopListening();
    }
  }

  void _startListening() {
    if (!_isListening) {
      if (!_hasComputedValue || hasSourceChanged()) {
        // Only reached when going from 0 to 1 listener. That listener was
        // just added and hasn't consumed any value yet, so notifying it would
        // carry no information — and would make addListener call back
        // synchronously, which listeners don't expect. Refresh quietly.
        _lastComputedValue = computeValue();
        _hasComputedValue = true;
      }
      startSourceListening();
      _isListening = true;
    }
  }

  void _stopListening() {
    if (_isListening) {
      stopSourceListening();
      _isListening = false;
    }
  }

  @override
  void addListener(VoidCallback listener) {
    final wasEmpty = !hasListeners;
    super.addListener(listener);
    if (wasEmpty) {
      _startListening();
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    final hadListeners = hasListeners;
    super.removeListener(listener);
    if (hadListeners && !hasListeners) {
      _stopListening();
    }
  }

  /// Forces a recomputation: immediately (notifying, even if the value is
  /// unchanged) when there are listeners, otherwise on the next read of
  /// [value].
  void invalidate() {
    _hasComputedValue = false;
    if (hasListeners) {
      _updateComputedValue();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopListening();
    super.dispose();
  }
}

/// A value computed from one [ValueListenable], recomputed when it changes.
///
/// ```dart
/// final counter = ValueNotifier(0);
/// final doubled = ComputedNotifier<int, int>(
///   source: counter,
///   compute: (value) => value * 2,
/// );
///
/// // Or, shorter:
/// final squared = counter.computed((value) => value * value);
/// ```
///
/// - **Lazy.** It listens to [source] only while it has listeners itself.
///   With none, reading [value] computes from the source's current value.
///   So when nothing on screen listens (see `VisibilityScope`), a whole chain
///   of computed values stops computing.
/// - **De-duplicated.** Listeners are notified only when the result changes
///   (`!=`, or [updateShouldNotify]).
///
/// **Treat source values as immutable: replace them, don't mutate them.**
/// Without listeners, it decides whether to recompute by comparing the
/// source's value with the one it last used. A mutable object changed in
/// place (still `==` to itself) looks unchanged, so the stale cached result
/// is returned. A collection changed in place, like `ListNotifier`, is not a
/// good upstream for a computed value.
///
/// The multi-source versions are [ComputedNotifier2] … [ComputedNotifier10].
/// They can **glitch**: changing two sources one after the other in the same
/// synchronous code recomputes and notifies twice, and the first notification
/// carries "new source 1 × old source 2". The UI doesn't notice (both
/// notifications land in the same frame and the build reads the final value),
/// but a listener with side effects (sending a request, writing to storage)
/// can see the in-between value. Don't hang side effects directly on a
/// multi-source computed value.
class ComputedNotifier<T, A> extends BaseComputedNotifier<T> {
  ComputedNotifier({
    required ValueListenable<A> source,
    required T Function(A value) compute,
    super.updateShouldNotify,
  }) : _source = source,
       _compute = compute;

  final ValueListenable<A> _source;
  final T Function(A value) _compute;
  A? _lastSourceValue;

  @override
  bool hasSourceChanged() => _lastSourceValue != _source.value;

  @override
  T computeValue() {
    final value = _lastSourceValue = _source.value;
    return _compute(value);
  }

  @override
  void startSourceListening() => _source.addListener(_updateComputedValue);

  @override
  void stopSourceListening() => _source.removeListener(_updateComputedValue);
}

extension ComputedNotifierExtension<T> on ValueListenable<T> {
  /// A [ComputedNotifier] that computes from this listenable.
  ComputedNotifier<R, T> computed<R>(
    R Function(T value) compute, {
    bool Function(R prev, R next)? updateShouldNotify,
  }) => ComputedNotifier(
    source: this,
    compute: compute,
    updateShouldNotify: updateShouldNotify,
  );
}
