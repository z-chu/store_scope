## 0.1.1

Documentation only — no code changes.

- The `visible:` example called `Badge(count: n)`, which doesn't compile. It
  is `Badge.count(count: n)`.
- The `IndexedStack` example now switches tabs. The selected index changes
  inside `setState`, so the stack rebuilds; before, `index: tab.value` was
  read once and never updated.
- Examples use `HoldingRow` instead of `Row`, which clashed with Flutter's
  `Row` widget.

## 0.1.0

- First release.
- Visibility: `VisibilityScope` (and `.indexed`), `VisibilityScope.of`,
  `VisibilityScope.alwaysVisible`, `AppForeground.instance`. Route coverage
  comes from `TickerMode`, so there is nothing to register.
- Gated builders: `.build` / `call`, `(a, b, …).build`,
  `ValueListenableBuilder2` … `ValueListenableBuilder10`. They follow the
  nearest `VisibilityScope`, stop listening while hidden, and rebuild once on
  becoming visible.
- `GatedNotifier` / `.gatedBy`, `GatedStreamBuilder`.
- Computed values: `ComputedNotifier`, `ComputedNotifier2` …
  `ComputedNotifier10`, `.computed`, `.computed2` … `.computed10`,
  `(a, b, …).computed`.
- `ListNotifier`, `.listen` / `ValueSubscription`.
