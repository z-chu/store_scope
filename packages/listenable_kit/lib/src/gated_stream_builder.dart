import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'visibility_scope.dart';

/// A [StreamBuilder] gated by visibility: while hidden it **keeps receiving
/// values but doesn't rebuild**; on becoming visible it rebuilds once with the
/// latest value, if one arrived meanwhile.
///
/// Meant for live lists that stay built but are often off screen — tabs of an
/// `IndexedStack`, or a page under a pushed route. A plain [StreamBuilder]
/// there keeps formatting and laying out every row on every event for nobody.
///
/// It differs from [StreamBuilder] only in when it rebuilds:
///
/// - **It never unsubscribes.** Unlike the other gated builders it stays
///   subscribed while hidden: cancelling a stream subscription can travel all
///   the way up (e.g. to a WebSocket subscription) and lose data. Gating holds
///   back what flows downstream; it never pauses the source.
/// - **Shows the latest value, not a snapshot.** Values keep arriving while
///   hidden, so on becoming visible it shows what is current — not what was
///   on screen when it was hidden.
/// - **Keeps the old value while hidden** — nothing is cleared.
///
/// The gate defaults to the nearest [VisibilityScope]; [visible] overrides it.
/// Outside any scope, it behaves like a plain [StreamBuilder].
class GatedStreamBuilder<T> extends StatefulWidget {
  const GatedStreamBuilder({
    super.key,
    required this.stream,
    required this.initialData,
    this.visible,
    required this.builder,
  });

  final Stream<T> stream;

  /// Shown until the first event, and again after switching to a new stream
  /// (like [StreamBuilder.initialData]).
  final T initialData;

  /// Whether this subtree is on screen. Defaults to the nearest
  /// [VisibilityScope].
  final ValueListenable<bool>? visible;

  final Widget Function(BuildContext context, T data) builder;

  @override
  State<GatedStreamBuilder<T>> createState() => _GatedStreamBuilderState<T>();
}

class _GatedStreamBuilderState<T> extends State<GatedStreamBuilder<T>> {
  late T _data;
  StreamSubscription<T>? _subscription;

  ValueListenable<bool>? _gate;

  /// A value arrived while hidden, so becoming visible must rebuild.
  bool _pendingRebuild = false;

  bool get _visible => _gate?.value ?? true;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    _subscribe();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateGate();
  }

  @override
  void didUpdateWidget(covariant GatedStreamBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _updateGate();
    // A new stream means a new subscription and starting over from
    // initialData — the old stream's last value doesn't belong to the new one
    // (same as StreamBuilder).
    if (oldWidget.stream != widget.stream) {
      _subscription?.cancel();
      _data = widget.initialData;
      _pendingRebuild = false;
      _subscribe();
    }
  }

  @override
  void dispose() {
    _gate?.removeListener(_onVisibleChanged);
    _subscription?.cancel();
    super.dispose();
  }

  void _updateGate() {
    final gate = widget.visible ?? VisibilityScope.of(context);
    if (gate == _gate) return;
    _gate?.removeListener(_onVisibleChanged);
    _gate = gate..addListener(_onVisibleChanged);
    // The gate changes before a build, which puts _data on screen anyway.
    _pendingRebuild = false;
  }

  void _subscribe() {
    _subscription = widget.stream.listen((data) {
      if (_visible) {
        setState(() => _data = data);
        return;
      }
      // Hidden: keep the value (it is what we show on becoming visible), but
      // don't rebuild.
      _data = data;
      _pendingRebuild = true;
    });
  }

  void _onVisibleChanged() {
    if (!_visible || !_pendingRebuild) return;
    _pendingRebuild = false;
    setState(() {}); // _data is already the latest value
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _data);
}
