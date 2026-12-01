import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listenable_kit/listenable_kit.dart';

void main() {
  late TestWidgetsFlutterBinding binding;

  setUp(() {
    binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  tearDown(() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  test('is a single shared instance', () {
    expect(identical(AppForeground.instance, AppForeground.instance), isTrue);
  });

  test('resumed is foreground; paused is not', () {
    final foreground = AppForeground.instance;
    final changes = <bool>[];
    void listener() => changes.add(foreground.value);
    foreground.addListener(listener);
    addTearDown(() => foreground.removeListener(listener));

    expect(foreground.value, isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(foreground.value, isFalse);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(foreground.value, isTrue);
    expect(changes, [false, true]);
  });

  test('a brief interruption (inactive) does not leave the foreground', () {
    final foreground = AppForeground.instance;
    var notified = 0;
    void listener() => notified++;
    foreground.addListener(listener);
    addTearDown(() => foreground.removeListener(listener));

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(foreground.value, isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(notified, 0);
  });

  test('hidden keeps the previous state in both directions', () {
    final foreground = AppForeground.instance;

    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(foreground.value, isTrue, reason: 'resumed → hidden');

    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(foreground.value, isFalse, reason: 'paused → hidden');
  });

  test('detached is not foreground', () {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    expect(AppForeground.instance.value, isFalse);
  });
}
