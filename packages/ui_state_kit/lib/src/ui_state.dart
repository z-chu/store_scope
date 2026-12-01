import 'package:flutter/widgets.dart';

/// The state of an async piece of UI: [UiInitial], [UiLoading], [UiSuccess]
/// or [UiFailure].
///
/// Use a non-nullable [T]; express "no data" with an empty collection or a
/// dedicated empty object. To ask "is there something to show?", always use
/// [hasValue] rather than checking [value] for null — the latter is wrong for
/// `UiState<void>` and for nullable types.
///
/// Prefer a `switch` expression when rendering, so the compiler checks that
/// every state is handled:
///
/// ```dart
/// switch (state) {
///   UiLoading() => const Spinner(),
///   UiSuccess(:final value) => ItemList(value),
///   UiFailure(:final retry) => ErrorRetry(onRetry: retry),
///   UiInitial() => const SizedBox.shrink(),
/// }
/// ```
sealed class UiState<T> {
  const UiState._();

  bool get isInitial => this is UiInitial<T>;
  bool get isLoading => this is UiLoading<T>;
  bool get isSuccess => this is UiSuccess<T>;
  bool get isFailure => this is UiFailure<T>;

  /// Whether there is data to show: the value of a [UiSuccess], or the
  /// [fallback] (previous data) carried by a [UiLoading] or [UiFailure].
  bool get hasValue => isSuccess || fallback != null;

  /// Whether this is a refresh over existing data. Use it to choose between a
  /// full-screen skeleton (first load) and a small progress indicator.
  bool get isRefreshing => isLoading && fallback != null;

  /// The value of a [UiSuccess]; null for every other state.
  T? get value => null;

  /// The previous data carried while loading or after a failure. Only
  /// [UiLoading] and [UiFailure] can have one.
  T? get fallback => null;

  /// The data to show: the [UiSuccess] value, otherwise the [fallback].
  T? get valueOrFallback => value ?? fallback;

  /// The data to show, when you know there is some.
  ///
  /// Uses the same rule as [hasValue] — a fallback counts — so
  /// `if (state.hasValue) use(state.requireValue)` never throws.
  ///
  /// Throws a [StateError] (mentioning the failure, if any) when there is no
  /// data.
  T get requireValue => switch (this) {
    UiSuccess<T>(value: final v) => v,
    UiLoading<T>(fallback: final f?) || UiFailure<T>(fallback: final f?) => f,
    UiFailure<T>(error: final e) =>
      throw StateError('UiState has no value (UiFailure: $e)'),
    _ => throw StateError('UiState has no value ($runtimeType)'),
  };

  /// Transforms the data, keeping the state and everything it carries
  /// (fallback, error, retry, canceler).
  ///
  /// Handy for deriving a view model from raw data: `UiState<Raw>` →
  /// `UiState<ViewData>`.
  UiState<R> mapValue<R>(R Function(T value) transform) {
    R? mapNullable(T? v) => v == null ? null : transform(v);
    return switch (this) {
      UiInitial<T>() => UiInitial<R>(),
      final UiLoading<T> s => UiLoading<R>(
        fallback: mapNullable(s.fallback),
        canceler: s.canceler,
      ),
      final UiSuccess<T> s => UiSuccess<R>(transform(s.value)),
      final UiFailure<T> s => UiFailure<R>(
        s.error,
        stackTrace: s.stackTrace,
        retry: s.retry,
        fallback: mapNullable(s.fallback),
      ),
    };
  }

  /// Builds a widget for each state. [onInitial] defaults to an empty box.
  ///
  /// A `switch` expression does the same job and lets the compiler check for
  /// missing states; use whichever reads better.
  Widget buildWidget({
    required Widget Function(UiLoading<T>) onLoading,
    required Widget Function(UiSuccess<T>) onSuccess,
    required Widget Function(UiFailure<T>) onFailure,
    Widget Function(UiInitial<T>)? onInitial,
  }) => switch (this) {
    final UiInitial<T> s => onInitial?.call(s) ?? const SizedBox.shrink(),
    final UiLoading<T> s => onLoading(s),
    final UiSuccess<T> s => onSuccess(s),
    final UiFailure<T> s => onFailure(s),
  };

  static UiState<T> initial<T>() => UiInitial<T>();

  static UiState<T> loading<T>({T? fallback, VoidCallback? canceler}) =>
      UiLoading<T>(fallback: fallback, canceler: canceler);

  static UiState<T> success<T>(T value) => UiSuccess<T>(value);

  static UiState<T> failure<T>(
    Object error, {
    StackTrace? stackTrace,
    VoidCallback? retry,
    T? fallback,
  }) => UiFailure<T>(
    error,
    stackTrace: stackTrace,
    retry: retry,
    fallback: fallback,
  );
}

/// Nothing has been requested yet.
final class UiInitial<T> extends UiState<T> {
  const UiInitial() : super._();

  @override
  bool operator ==(Object other) => other is UiInitial<T>;

  @override
  int get hashCode => Object.hash(UiInitial, T);

  @override
  String toString() => 'UiInitial<$T>()';
}

/// A request is in flight. [fallback] holds the previous data, if kept.
final class UiLoading<T> extends UiState<T> {
  @override
  final T? fallback;

  /// Cancels this load. [UiStateNotifier.run] wires it up automatically, so
  /// the UI can cancel without knowing where the data comes from. Optional
  /// when constructing a state by hand.
  final VoidCallback? canceler;

  const UiLoading({this.fallback, this.canceler}) : super._();

  void cancel() => canceler?.call();

  // Equality looks at data only, never at callbacks: every emission carries a
  // fresh closure, so comparing them would defeat de-duplication.
  // Note that when a ValueNotifier sees an equal value it doesn't store it, so
  // the new state's closure is dropped — closures must therefore point at a
  // stable target. UiStateNotifier.run satisfies this: canceler always points
  // at the notifier's cancel().
  @override
  bool operator ==(Object other) =>
      other is UiLoading<T> && other.fallback == fallback;

  @override
  int get hashCode => Object.hash(UiLoading, T, fallback);

  @override
  String toString() => 'UiLoading<$T>(hasFallback: ${fallback != null})';
}

/// The request succeeded with [value].
final class UiSuccess<T> extends UiState<T> {
  @override
  final T value;

  const UiSuccess(this.value) : super._();

  // Deliberately no == override: T is often a large list whose elements have
  // no ==, so a deep comparison would cost O(n) and still not save a rebuild.
  // Listeners that need de-duplication can use a derived notifier with their
  // own comparison.

  @override
  String toString() => 'UiSuccess<$T>($value)';
}

/// The request failed with [error]. [retry] re-runs it; [fallback] holds the
/// previous data, if kept.
final class UiFailure<T> extends UiState<T> {
  final Object error;
  final StackTrace? stackTrace;
  final VoidCallback? retry;
  @override
  final T? fallback;

  const UiFailure(this.error, {this.stackTrace, this.retry, this.fallback})
    : super._();

  // Equality ignores retry, for the same reason as UiLoading.
  @override
  bool operator ==(Object other) =>
      other is UiFailure<T> &&
      other.error == error &&
      other.fallback == fallback;

  @override
  int get hashCode => Object.hash(UiFailure, T, error, fallback);

  @override
  String toString() => 'UiFailure<$T>($error)';
}

extension UiStateValueNotifierX<T> on ValueNotifier<UiState<T>> {
  /// Sets the state only when there is nothing to show yet
  /// (see [UiState.hasValue]).
  void updateIfEmpty(UiState<T> Function() newState) {
    if (!value.hasValue) {
      value = newState();
    }
  }
}
