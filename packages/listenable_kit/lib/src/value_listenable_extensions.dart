import 'package:flutter/foundation.dart' show ValueListenable, VoidCallback;
import 'package:flutter/widgets.dart';

import 'gated_value_listenable_builder.dart';

extension ValueListenableBuildExtension<T> on ValueListenable<T> {
  /// A widget that rebuilds with this listenable's value. Shorthand for
  /// [GatedValueListenableBuilder]; the callback gets just the value.
  ///
  /// ```dart
  /// counter.build((value) => Text('$value'))
  /// ```
  ///
  /// Gated by visibility: by default it follows the nearest `VisibilityScope`;
  /// pass [visible] to use another gate, or `VisibilityScope.alwaysVisible` to
  /// turn gating off. While not visible it stops listening; when it becomes
  /// visible again it rebuilds once with the current value.
  ///
  /// For several listenables, use a record:
  /// `(a, b).build((valueA, valueB) => …)`.
  Widget build(
    Widget Function(T value) builder, {
    ValueListenable<bool>? visible,
  }) => GatedValueListenableBuilder<T>(
    valueListenable: this,
    visible: visible,
    builder: (context, value, child) => builder(value),
  );

  /// Same as [build]: `counter((value) => Text('$value'))`.
  Widget call(
    Widget Function(T value) builder, {
    ValueListenable<bool>? visible,
  }) => build(builder, visible: visible);
}

/// A handle returned by [ValueListenableListenExtension.listen].
///
/// Shaped like `StreamSubscription.cancel()`. Calling [cancel] more than once
/// is safe.
class ValueSubscription {
  ValueSubscription._(this._detach);

  final VoidCallback _detach;
  bool _cancelled = false;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _detach();
  }
}

extension ValueListenableListenExtension<T> on ValueListenable<T> {
  /// Calls [onChanged] with the new value every time this listenable
  /// notifies, until the returned subscription is cancelled.
  ///
  /// Unlike [addListener], the callback receives the value, and you don't
  /// have to keep the same closure around to remove it.
  ///
  /// It is **not** called with the current value when subscribing — only on
  /// later changes. Read [value] first if you need it.
  ///
  /// Not gated by visibility: a subscription held by a view model keeps
  /// lazy upstreams (such as `ComputedNotifier`) computing for as long as it
  /// lives.
  ValueSubscription listen(void Function(T value) onChanged) {
    void handler() => onChanged(value);
    addListener(handler);
    return ValueSubscription._(() => removeListener(handler));
  }
}
