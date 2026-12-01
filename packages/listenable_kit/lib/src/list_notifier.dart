import 'dart:collection';
import 'dart:math' show Random;

import 'package:flutter/foundation.dart' show ChangeNotifier, ValueListenable;

/// A listenable `List`. It implements the full [List] interface, so you can
/// `add`, `sort` or `removeWhere` in place, and every change — including bulk
/// changes — notifies listeners exactly once. It is a [ValueListenable], so
/// any builder that takes one works with it.
///
/// ## Choosing between this and `ValueNotifier<List<T>>`
///
/// Strengths:
/// - Each change costs O(1) to O(size of the change), with no copy of the
///   whole list. Good for large lists with frequent small changes — e.g. a few
///   hundred rows where a WebSocket updates one row every second. Replacing an
///   immutable list would copy the whole thing on every tick.
/// - It *is* a list: call `notifier.sort()` or pass it to anything that takes
///   a `List`, instead of `notifier.value = [...notifier.value]..sort()`.
/// - No `==` trap: with a `ValueNotifier`, mutating in place and assigning the
///   same instance back is silently ignored. Here, in-place change is the API.
///
/// Costs (use `ValueNotifier<List<T>>` with immutable replacement instead):
/// - **No snapshots.** [value] is a read-only view of the same underlying
///   list: its identity never changes, its contents do. There is no "old
///   value" to diff against, and derived values that skip work by comparing
///   values (such as `ComputedNotifier`) will think it never changed.
/// - **Holding on to [value] is unsafe.** Async code that keeps it for later
///   may see different contents; changing the list while iterating throws a
///   [ConcurrentModificationError].
///
/// In short: use this for large, frequently and slightly changed lists; use
/// an immutable `ValueNotifier<List<T>>` when you need old-vs-new
/// comparisons, derived values, or to hand the value to async code.
///
/// Also note:
/// - Growing `length` (e.g. `length = 10`) pads with null, which throws for a
///   non-nullable `T` — that's the [List] contract. Shrinking truncates;
///   `length = 0` is the same as [clear].
/// - `[]=` follows the `ValueNotifier` convention: writing a value `==` to the
///   current one doesn't notify. If `T`'s `==` only compares an id, field
///   updates are silently dropped; use [update] to force a notification.
/// - Builders work fine with it: they don't compare values, they rebuild on
///   every notification, so the constant identity of [value] doesn't matter.
///   The costs above only apply to layers that compare values.
/// - Don't change the list synchronously inside a listener: that starts a
///   nested round of notifications (listeners later in the list are called
///   twice), and an unconditional change recurses until the stack overflows.
/// - Don't change it during build or layout ("setState() called during
///   build"). Since it is a [List], watch out for functions you pass it to
///   that sort or modify their argument — that notifies too.
class ListNotifier<T> extends ChangeNotifier
    with ListMixin<T>
    implements ValueListenable<List<T>> {
  /// Copies [data] as the initial contents; later changes to either list
  /// don't affect the other.
  ListNotifier([List<T>? data])
    : _data = data == null ? <T>[] : List<T>.of(data);

  final List<T> _data;

  late final UnmodifiableListView<T> _view = UnmodifiableListView<T>(_data);

  @override
  List<T> get value => _view;

  /// Makes any number of changes in [fn], then notifies once.
  void update(void Function(List<T> data) fn) {
    fn(_data);
    notifyListeners();
  }

  /// Replaces the whole contents with [newContents], notifying once (instead
  /// of twice for `clear()` + `addAll()`), e.g. after a full REST refresh.
  void replaceAll(Iterable<T> newContents) {
    _data
      ..clear()
      ..addAll(newContents);
    notifyListeners();
  }

  // The read-only methods below go straight to _data, skipping ListMixin's
  // element-by-element this[i] calls: cheaper when builds iterate a large
  // list often.

  @override
  Iterator<T> get iterator => _data.iterator;

  @override
  void forEach(void Function(T element) action) => _data.forEach(action);

  @override
  int indexOf(Object? element, [int start = 0]) {
    if (start < 0) start = 0;
    for (var i = start; i < _data.length; i++) {
      if (_data[i] == element) return i;
    }
    return -1;
  }

  @override
  bool contains(Object? element) => _data.contains(element);

  @override
  List<T> toList({bool growable = true}) => _data.toList(growable: growable);

  @override
  List<T> sublist(int start, [int? end]) => _data.sublist(start, end);

  @override
  Iterable<T> getRange(int start, int end) => _data.getRange(start, end);

  @override
  int get length => _data.length;

  @override
  set length(int newLength) {
    if (newLength == _data.length) return;
    _data.length = newLength;
    notifyListeners();
  }

  @override
  T operator [](int index) => _data[index];

  @override
  void operator []=(int index, T value) {
    if (_data[index] == value) return;
    _data[index] = value;
    notifyListeners();
  }

  @override
  void add(T element) {
    _data.add(element);
    notifyListeners();
  }

  @override
  void addAll(Iterable<T> iterable) {
    final before = _data.length;
    _data.addAll(iterable);
    if (_data.length != before) notifyListeners();
  }

  @override
  void insert(int index, T element) {
    _data.insert(index, element);
    notifyListeners();
  }

  @override
  void insertAll(int index, Iterable<T> iterable) {
    final before = _data.length;
    _data.insertAll(index, iterable);
    if (_data.length != before) notifyListeners();
  }

  @override
  bool remove(Object? element) {
    final removed = _data.remove(element);
    if (removed) notifyListeners();
    return removed;
  }

  @override
  T removeAt(int index) {
    final removed = _data.removeAt(index);
    notifyListeners();
    return removed;
  }

  @override
  T removeLast() {
    final removed = _data.removeLast();
    notifyListeners();
    return removed;
  }

  @override
  void removeWhere(bool Function(T element) test) {
    final before = _data.length;
    _data.removeWhere(test);
    if (_data.length != before) notifyListeners();
  }

  @override
  void retainWhere(bool Function(T element) test) {
    final before = _data.length;
    _data.retainWhere(test);
    if (_data.length != before) notifyListeners();
  }

  @override
  void removeRange(int start, int end) {
    _data.removeRange(start, end);
    if (end > start) notifyListeners();
  }

  @override
  void replaceRange(int start, int end, Iterable<T> newContents) {
    _data.replaceRange(start, end, newContents);
    notifyListeners();
  }

  @override
  void setRange(int start, int end, Iterable<T> iterable, [int skipCount = 0]) {
    _data.setRange(start, end, iterable, skipCount);
    if (end > start) notifyListeners();
  }

  @override
  void setAll(int index, Iterable<T> iterable) {
    _data.setAll(index, iterable);
    notifyListeners();
  }

  @override
  void fillRange(int start, int end, [T? fill]) {
    _data.fillRange(start, end, fill);
    if (end > start) notifyListeners();
  }

  @override
  void clear() {
    if (_data.isEmpty) return;
    _data.clear();
    notifyListeners();
  }

  @override
  void sort([int Function(T a, T b)? compare]) {
    _data.sort(compare);
    notifyListeners();
  }

  @override
  void shuffle([Random? random]) {
    _data.shuffle(random);
    notifyListeners();
  }
}
