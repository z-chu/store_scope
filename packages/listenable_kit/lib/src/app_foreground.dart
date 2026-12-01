import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Whether the app is in the foreground, as a [ValueListenable].
///
/// Use [AppForeground.instance] anywhere — a view model or a service doesn't
/// need a [BuildContext] or its own [WidgetsBindingObserver]. Every
/// `VisibilityScope` also reads it (unless built with
/// `useAppForeground: false`).
///
/// The app leaves the foreground only when it is sent away or is about to
/// exit; brief interruptions don't count:
///
/// | [AppLifecycleState] | [value] |
/// |---|---|
/// | `resumed` | `true` |
/// | `paused`, `detached` | `false` |
/// | `inactive`, `hidden` | unchanged |
///
/// `inactive` and `hidden` keep the previous value because they are often
/// short and frequent (an incoming call, a system dialog, the app switcher on
/// iOS). Flipping on them would tear down and rebuild long-lived connections
/// and periodic work again and again.
final class AppForeground extends ChangeNotifier
    with WidgetsBindingObserver
    implements ValueListenable<bool> {
  AppForeground._() {
    final binding = WidgetsBinding.instance;
    _value = _foregroundOf(
      binding.lifecycleState ?? AppLifecycleState.resumed,
      previous: true,
    );
    binding.addObserver(this);
  }

  static AppForeground? _instance;

  /// The app-wide instance, created on first access. It registers a single
  /// [WidgetsBindingObserver] and lives as long as the app — don't dispose
  /// it. The binding must exist first (`runApp` or
  /// `WidgetsFlutterBinding.ensureInitialized()`; in tests, any test
  /// binding).
  static AppForeground get instance => _instance ??= AppForeground._();

  late bool _value;

  @override
  bool get value => _value;

  static bool _foregroundOf(AppLifecycleState state, {required bool previous}) {
    switch (state) {
      case AppLifecycleState.resumed:
        return true;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        return false;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        return previous;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final next = _foregroundOf(state, previous: _value);
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }
}
