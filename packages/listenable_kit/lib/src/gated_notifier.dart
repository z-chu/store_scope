import 'package:flutter/foundation.dart'
    show ChangeNotifier, ValueListenable, VoidCallback;

/// A [ValueListenable] that passes [source]'s notifications on only while
/// [visible] is true — the same gating the builders apply, for code that
/// doesn't go through a builder.
///
/// - **While visible** it forwards every notification, even if the value is
///   the same instance (a collection changed in place).
/// - **While hidden** it stops listening to the source altogether, so a lazy
///   upstream (such as `ComputedNotifier`) stops computing. [value] stays at
///   the last value passed on — nothing is cleared.
/// - **On becoming visible** it listens again and notifies once,
///   unconditionally (it can't know whether the source changed meanwhile),
///   with the source's latest value. Values in between are not replayed.
///
/// Like `ComputedNotifier` it is lazy: with no listeners it doesn't listen to
/// anything, and [value] reads the source directly.
///
/// Gating only holds back what flows downstream; it never pauses the source
/// itself. Because [value] can be stale while hidden, use it for what is
/// shown, not for decisions.
///
/// ```dart
/// final rows = positions.gatedBy(VisibilityScope.of(context)).computed(toRows);
/// ```
class GatedNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  GatedNotifier({
    required ValueListenable<T> source,
    required ValueListenable<bool> visible,
  }) : _source = source,
       _visible = visible;

  final ValueListenable<T> _source;
  final ValueListenable<bool> _visible;

  /// The last value passed on downstream. Not read at construction, so a
  /// lazy source isn't computed just because a gate was put on it.
  late T _held;

  bool _isListening = false;
  bool _sourceAttached = false;
  bool _disposed = false;

  @override
  T get value {
    if (!_isListening) _held = _source.value;
    return _held;
  }

  void _onSourceChanged() {
    // No equality check: the source may be a collection changed in place and
    // notified as the same instance; pass it on regardless.
    _held = _source.value;
    notifyListeners();
  }

  void _onVisibleChanged() {
    if (_visible.value) {
      if (_sourceAttached) return; // the gate notified without changing
      _attachSource();
      _held = _source.value;
      notifyListeners();
    } else {
      _detachSource();
    }
  }

  void _attachSource() {
    if (_sourceAttached) return;
    _source.addListener(_onSourceChanged);
    _sourceAttached = true;
  }

  void _detachSource() {
    if (!_sourceAttached) return;
    _source.removeListener(_onSourceChanged);
    _sourceAttached = false;
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    // A listener may remove itself during this round of notifications; the
    // check in removeListener misses that, so catch it here.
    if (!_disposed && _isListening && !hasListeners) {
      _stopListening();
    }
  }

  void _startListening() {
    if (_isListening) return;
    // Going from 0 to 1 listener: that listener hasn't seen any value yet, so
    // refresh quietly instead of notifying.
    _held = _source.value;
    _visible.addListener(_onVisibleChanged);
    if (_visible.value) _attachSource();
    _isListening = true;
  }

  void _stopListening() {
    if (!_isListening) return;
    _detachSource();
    _visible.removeListener(_onVisibleChanged);
    _isListening = false;
  }

  @override
  void addListener(VoidCallback listener) {
    final wasEmpty = !hasListeners;
    super.addListener(listener);
    if (wasEmpty) _startListening();
  }

  @override
  void removeListener(VoidCallback listener) {
    final hadListeners = hasListeners;
    super.removeListener(listener);
    if (hadListeners && !hasListeners) _stopListening();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopListening();
    super.dispose();
  }
}

extension GatedNotifierExtension<T> on ValueListenable<T> {
  /// This listenable, passed on only while [visible] is true. See
  /// [GatedNotifier].
  GatedNotifier<T> gatedBy(ValueListenable<bool> visible) =>
      GatedNotifier(source: this, visible: visible);
}
