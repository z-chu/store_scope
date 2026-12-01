/// ValueNotifier tools for Flutter, with LiveData-style visibility gating.
///
/// - Visibility: [VisibilityScope], [AppForeground].
/// - Builders: [GatedValueListenableBuilder] (shorter: `.build`),
///   [ValueListenableBuilder2] … 10 (shorter: `(a, b).build`),
///   [GatedStreamBuilder] — gated by the nearest [VisibilityScope].
/// - Derived values: [ComputedNotifier] … 10, `.computed`, [GatedNotifier].
/// - [ListNotifier], `.listen`.
library;

// Re-exported for convenience: most of this API takes or returns one.
export 'package:flutter/foundation.dart' show ValueListenable;

export 'src/app_foreground.dart';
export 'src/computed_notifier.dart';
export 'src/gated_notifier.dart';
export 'src/gated_stream_builder.dart';
export 'src/gated_value_listenable_builder.dart';
export 'src/list_notifier.dart';
export 'src/value_listenable_builders.dart';
export 'src/value_listenable_extensions.dart';
export 'src/visibility_scope.dart';
