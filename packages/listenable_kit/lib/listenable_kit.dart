/// Tools for Flutter's `ValueNotifier` / `ValueListenable`.
///
/// - Derived values: [ComputedNotifier] … 10, `.computed`, [GatedNotifier].
/// - Builders: `.build`, `(a, b).build`, [ValueListenableBuilder2] … 10,
///   [GatedStreamBuilder] — gated by the nearest [VisibilityScope].
/// - [ListNotifier], `.listen`.
/// - Optional, for apps that keep pages alive: [VisibilityScope],
///   [AppForeground] — widgets stop listening while their page is off screen.
library;

// Re-exported for convenience: most of this API takes or returns one.
export 'package:flutter/foundation.dart' show ValueListenable;

export 'src/app_foreground.dart';
export 'src/computed_notifier.dart';
export 'src/gated_notifier.dart';
export 'src/gated_stream_builder.dart';
export 'src/list_notifier.dart';
export 'src/value_listenable_builders.dart';
export 'src/value_listenable_extensions.dart';
export 'src/visibility_scope.dart';
