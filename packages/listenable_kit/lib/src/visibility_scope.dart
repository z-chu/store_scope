import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'app_foreground.dart';

/// Marks a subtree that can be on screen or not, and tells everything inside
/// it through [VisibilityScope.of].
///
/// The subtree is **visible** when all of these hold:
///
/// - every enclosing [VisibilityScope] is visible;
/// - it is [selected] (or, with [VisibilityScope.indexed], `currentIndex`
///   equals `index`) — you say which child of your container is showing;
/// - no opaque route covers it. Nothing to register: Flutter already turns
///   [TickerMode] off for routes hidden under an opaque route, and the scope
///   reads that. Dialogs and bottom sheets don't hide what's behind them;
/// - the app is in the foreground ([AppForeground]), unless
///   [useAppForeground] is false.
///
/// ```dart
/// IndexedStack(
///   index: tab.value,
///   children: [
///     VisibilityScope.indexed(index: 0, currentIndex: tab, child: HomePage()),
///     VisibilityScope.indexed(index: 1, currentIndex: tab, child: MarketPage()),
///   ],
/// )
/// ```
///
/// The gated builders in this package (`GatedValueListenableBuilder`,
/// `GatedValueListenableBuilder2` …, their `.build` shorthands and
/// `GatedStreamBuilder`) follow the nearest scope automatically.
/// `ValueListenableBuilder2` … don't; like Flutter's `ValueListenableBuilder`,
/// they always listen.
///
/// ## Timing
///
/// A change that happens outside a frame (a tab tap, the app going to the
/// background) takes effect immediately. A change noticed while a frame is
/// being built — which is when route coverage changes — takes effect right
/// after that frame, so listeners are never notified during a build. A
/// full-screen route counts as covering once its transition has finished;
/// popping it shows the page again from the first frame.
///
/// Anything that turns [TickerMode] off hides the subtree too, e.g. an
/// unselected tab of `CupertinoTabScaffold`, or
/// `Visibility(visible: false, maintainState: true)`. To treat such a subtree
/// as visible anyway, pass `visible:` to the builders inside it.
class VisibilityScope extends StatefulWidget {
  /// A scope that is visible while [selected] is true.
  ///
  /// [selected] must be the same instance for the life of the scope — don't
  /// create it in `build`.
  const VisibilityScope({
    super.key,
    required ValueListenable<bool> this.selected,
    this.useAppForeground = true,
    required this.child,
  }) : index = null,
       currentIndex = null;

  /// A scope that is visible while [currentIndex] equals [index] — the usual
  /// shape for `IndexedStack`, `TabBarView` and `PageView` children.
  ///
  /// [currentIndex] must be the same instance for the life of the scope —
  /// don't create it in `build`.
  const VisibilityScope.indexed({
    super.key,
    required int this.index,
    required ValueListenable<int> this.currentIndex,
    this.useAppForeground = true,
    required this.child,
  }) : selected = null;

  /// Whether this child is the one showing. Null for
  /// [VisibilityScope.indexed].
  final ValueListenable<bool>? selected;

  /// This child's index. Null unless built with [VisibilityScope.indexed].
  final int? index;

  /// The index of the child showing. Null unless built with
  /// [VisibilityScope.indexed].
  final ValueListenable<int>? currentIndex;

  /// Whether the app being in the background hides this subtree. Defaults to
  /// true.
  final bool useAppForeground;

  final Widget child;

  /// A gate that is always open. Pass it as `visible:` to turn gating off.
  static const ValueListenable<bool> alwaysVisible = _AlwaysVisible();

  /// Whether the subtree at [context] is visible, from the nearest
  /// [VisibilityScope]. Outside any scope, returns [alwaysVisible].
  ///
  /// The returned listenable stays the same for the life of the scope; hand
  /// it to a view model if it needs to pause work while the page is hidden.
  static ValueListenable<bool> of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_VisibilityInherited>()
          ?.visible ??
      alwaysVisible;

  @override
  State<VisibilityScope> createState() => _VisibilityScopeState();
}

class _AlwaysVisible implements ValueListenable<bool> {
  const _AlwaysVisible();

  @override
  bool get value => true;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

class _VisibilityScopeState extends State<VisibilityScope> {
  ValueNotifier<bool>? _visible;
  ValueListenable<bool>? _parent;
  ValueListenable<TickerModeData>? _tickerMode;
  bool _flipScheduled = false;

  Listenable get _selection => widget.selected ?? widget.currentIndex!;

  bool get _isSelected =>
      widget.selected?.value ?? widget.currentIndex!.value == widget.index;

  bool _compute() =>
      (_parent?.value ?? true) &&
      _isSelected &&
      (_tickerMode?.value.enabled ?? true) &&
      (!widget.useAppForeground || AppForeground.instance.value);

  @override
  void initState() {
    super.initState();
    _selection.addListener(_onSourceChanged);
    if (widget.useAppForeground) {
      AppForeground.instance.addListener(_onSourceChanged);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent =
        context
            .dependOnInheritedWidgetOfExactType<_VisibilityInherited>()
            ?.visible;
    if (parent != _parent) {
      _parent?.removeListener(_onSourceChanged);
      _parent = parent?..addListener(_onSourceChanged);
    }
    // TickerMode.getValuesNotifier doesn't create a dependency, so it is
    // fetched again here and in activate() (the scope may have moved).
    _updateTickerMode();

    if (_visible == null) {
      _visible = ValueNotifier(_compute());
    } else {
      _onSourceChanged();
    }
  }

  @override
  void activate() {
    super.activate();
    _updateTickerMode();
    _onSourceChanged();
  }

  void _updateTickerMode() {
    final tickerMode = TickerMode.getValuesNotifier(context);
    if (tickerMode == _tickerMode) return;
    _tickerMode?.removeListener(_onSourceChanged);
    _tickerMode = tickerMode..addListener(_onSourceChanged);
  }

  @override
  void didUpdateWidget(covariant VisibilityScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(
      oldWidget.selected == widget.selected &&
          oldWidget.currentIndex == widget.currentIndex,
      'VisibilityScope: selected / currentIndex must be the same instance for '
      'the life of the scope. Create it outside build (e.g. in a State or a '
      'view model).',
    );
    // In release builds the assert is gone: follow the new listenable anyway
    // rather than leaving the listener on the old one.
    if (oldWidget.selected != widget.selected ||
        oldWidget.currentIndex != widget.currentIndex) {
      (oldWidget.selected ?? oldWidget.currentIndex!).removeListener(
        _onSourceChanged,
      );
      _selection.addListener(_onSourceChanged);
    }
    if (oldWidget.useAppForeground != widget.useAppForeground) {
      if (widget.useAppForeground) {
        AppForeground.instance.addListener(_onSourceChanged);
      } else {
        AppForeground.instance.removeListener(_onSourceChanged);
      }
    }
    _onSourceChanged();
  }

  /// Applies a change now, or right after the frame if one is being built:
  /// notifying during a build would make listeners call setState mid-build.
  /// (Outside a frame it can't wait: addPostFrameCallback doesn't schedule a
  /// frame, so the change could be delayed indefinitely.)
  void _onSourceChanged() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _visible!.value = _compute();
      return;
    }
    if (_flipScheduled) return;
    _flipScheduled = true;
    scheduler.addPostFrameCallback((_) {
      _flipScheduled = false;
      if (mounted) _visible!.value = _compute();
    }, debugLabel: 'VisibilityScope.flip');
  }

  @override
  void dispose() {
    _selection.removeListener(_onSourceChanged);
    if (widget.useAppForeground) {
      AppForeground.instance.removeListener(_onSourceChanged);
    }
    _parent?.removeListener(_onSourceChanged);
    _tickerMode?.removeListener(_onSourceChanged);
    _visible!.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _VisibilityInherited(visible: _visible!, child: widget.child);
}

class _VisibilityInherited extends InheritedWidget {
  const _VisibilityInherited({required this.visible, required super.child});

  final ValueListenable<bool> visible;

  @override
  bool updateShouldNotify(_VisibilityInherited oldWidget) =>
      visible != oldWidget.visible;
}
