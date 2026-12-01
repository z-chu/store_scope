import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'visibility_scope.dart';

/// The gated listening behind every builder in this package. Not exported.
///
/// While [visible] (default: the nearest [VisibilityScope]) is true, it
/// listens to [listenables] and rebuilds on every notification. While false it
/// doesn't listen to them at all — so lazy upstreams such as
/// `ComputedNotifier` stop computing — and on becoming visible again it
/// rebuilds once, unconditionally, since it can't know whether anything
/// changed meanwhile (ADR 0001).
///
/// [builder] reads the listenables' current values itself.
class GatedListenablesBuilder extends StatefulWidget {
  const GatedListenablesBuilder({
    super.key,
    required this.listenables,
    required this.visible,
    required this.builder,
  });

  final List<Listenable> listenables;
  final ValueListenable<bool>? visible;
  final WidgetBuilder builder;

  @override
  State<GatedListenablesBuilder> createState() =>
      _GatedListenablesBuilderState();
}

class _GatedListenablesBuilderState extends State<GatedListenablesBuilder> {
  ValueListenable<bool>? _gate;

  /// The listenables currently listened to; empty while hidden.
  List<Listenable> _attached = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateGate();
  }

  @override
  void didUpdateWidget(covariant GatedListenablesBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _updateGate();
    if (!listEquals(oldWidget.listenables, widget.listenables)) _sync();
  }

  void _updateGate() {
    final gate = widget.visible ?? VisibilityScope.of(context);
    if (gate != _gate) {
      _gate?.removeListener(_onGateChanged);
      _gate = gate..addListener(_onGateChanged);
    }
    _sync();
  }

  /// Listens to the current listenables if visible, to none otherwise.
  void _sync() {
    final want = _gate!.value ? widget.listenables : const <Listenable>[];
    if (listEquals(want, _attached)) return;
    for (final l in _attached) {
      l.removeListener(_onChanged);
    }
    _attached = List.of(want);
    for (final l in _attached) {
      l.addListener(_onChanged);
    }
  }

  void _onGateChanged() {
    final wasAttached = _attached.isNotEmpty;
    _sync();
    if (!wasAttached && _gate!.value) setState(() {});
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _gate?.removeListener(_onGateChanged);
    for (final l in _attached) {
      l.removeListener(_onChanged);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
