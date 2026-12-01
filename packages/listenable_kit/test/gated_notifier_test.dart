import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

class _Source<T> extends ValueNotifier<T> {
  _Source(super.value);

  bool get listened => hasListeners;

  void notify() => notifyListeners();
}

void main() {
  late _Source<int> data;
  late _Source<bool> visible;

  setUp(() {
    data = _Source(1);
    visible = _Source(true);
  });

  tearDown(() {
    data.dispose();
    visible.dispose();
  });

  test('follows every change while visible', () {
    final gated = data.gatedBy(visible);
    final got = <int>[];
    gated.addListener(() => got.add(gated.value));

    data.value = 2;
    data.value = 3;

    expect(got, [2, 3]);
  });

  test('while hidden: no notifications, value stays at the last one passed '
      'on', () {
    final gated = data.gatedBy(visible);
    var notified = 0;
    gated.addListener(() => notified++);

    visible.value = false;
    data.value = 2;
    data.value = 3;

    expect(notified, 0);
    expect(gated.value, 1);
  });

  test('while hidden it stops listening to the source', () {
    final gated = data.gatedBy(visible);
    gated.addListener(() {});
    expect(data.listened, isTrue);

    visible.value = false;
    expect(data.listened, isFalse);

    visible.value = true;
    expect(data.listened, isTrue);
  });

  test('on becoming visible it notifies once, with the latest value', () {
    final gated = data.gatedBy(visible);
    final got = <int>[];
    gated.addListener(() => got.add(gated.value));

    visible.value = false;
    data.value = 2;
    data.value = 3;
    data.value = 9;
    visible.value = true;

    expect(got, [9], reason: 'only the latest, 9; 2 and 3 are not replayed');
  });

  test('on becoming visible it notifies even if the source did not change', () {
    final gated = data.gatedBy(visible);
    var notified = 0;
    gated.addListener(() => notified++);

    visible.value = false;
    visible.value = true;

    expect(notified, 1);
  });

  test('first listener added while hidden: value is the current one', () {
    visible.value = false;
    data.value = 5;
    final gated = data.gatedBy(visible);
    gated.addListener(() {});

    expect(gated.value, 5);
    expect(data.listened, isFalse);
    data.value = 6;
    expect(gated.value, 5);
    visible.value = true;
    expect(gated.value, 6);
  });

  test('with no listeners, value reads the source directly', () {
    final gated = data.gatedBy(visible);
    visible.value = false;
    data.value = 7;

    expect(gated.value, 7);
  });

  test('a collection changed in place (same instance) still notifies while '
      'visible', () {
    final list = _Source<List<int>>([1]);
    addTearDown(list.dispose);
    final gated = list.gatedBy(visible);
    var notified = 0;
    gated.addListener(() => notified++);

    list.value.add(2);
    list.notify();

    expect(notified, 1);
  });

  test('an upstream computed value does not compute while hidden', () {
    var computeCount = 0;
    final derived = data.computed((d) {
      computeCount++;
      return d * 10;
    });
    final gated = derived.gatedBy(visible);
    gated.addListener(() {});
    computeCount = 0;

    visible.value = false;
    for (var i = 2; i < 100; i++) {
      data.value = i;
    }
    expect(computeCount, 0);

    visible.value = true;
    expect(computeCount, 1);
    expect(gated.value, 990);
  });

  test('a downstream computed value computes once on becoming visible', () {
    var computeCount = 0;
    final derived = data.gatedBy(visible).computed((d) {
      computeCount++;
      return d * 10;
    });
    derived.addListener(() {});
    computeCount = 0;

    visible.value = false;
    for (var i = 2; i < 100; i++) {
      data.value = i;
    }
    expect(computeCount, 0);

    visible.value = true;
    expect(computeCount, 1);
    expect(derived.value, 990);
  });

  test('once every listener is removed it lets go of both inputs', () {
    final gated = data.gatedBy(visible);
    void listener() {}
    gated.addListener(listener);
    gated.removeListener(listener);

    expect(data.listened, isFalse);
    expect(visible.listened, isFalse);
  });

  test('creating it does not read a lazy source', () {
    var computeCount = 0;
    final derived = data.computed((d) {
      computeCount++;
      return d;
    });
    derived.gatedBy(visible);
    expect(computeCount, 0);
  });

  test('a gate that notifies without changing does not notify twice', () {
    final gated = data.gatedBy(visible);
    var notified = 0;
    gated.addListener(() => notified++);

    visible.notify(); // still true
    expect(notified, 0);
  });
}
