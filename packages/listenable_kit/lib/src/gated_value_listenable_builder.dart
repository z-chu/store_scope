import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import 'gated_listenables_builder.dart';

/// Flutter's [ValueListenableBuilder], with the same parameters, gated by
/// visibility.
///
/// By default it follows the nearest `VisibilityScope`. While that subtree is
/// hidden, it stops listening to [valueListenable] and doesn't rebuild; when it
/// becomes visible again, it rebuilds once with the current value. Pass
/// [visible] to use another gate, or `VisibilityScope.alwaysVisible` to turn
/// gating off.
///
/// Switching from [ValueListenableBuilder] only changes the class name:
///
/// ```dart
/// GatedValueListenableBuilder<int>(
///   valueListenable: vm.count,
///   builder: (context, count, child) {
///     return Text('$count');
///   },
/// )
/// ```
///
/// Shorter: `vm.count.build((count) => Text('$count'))`.
class GatedValueListenableBuilder<T> extends StatelessWidget {
  const GatedValueListenableBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.child,
    this.visible,
  });

  /// The listenable whose value is built.
  final ValueListenable<T> valueListenable;

  /// Builds with the current value. [child] is passed through unchanged, for a
  /// subtree that doesn't depend on the value.
  final ValueWidgetBuilder<T> builder;

  final Widget? child;

  /// Whether this subtree is on screen. Defaults to the nearest
  /// `VisibilityScope`.
  final ValueListenable<bool>? visible;

  @override
  Widget build(BuildContext context) => GatedListenablesBuilder(
    listenables: [valueListenable],
    visible: visible,
    builder: (context) => builder(context, valueListenable.value, child),
  );
}
