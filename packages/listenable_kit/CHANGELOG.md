## 0.1.2

- `GatedValueListenableBuilder<T>`: Flutter's `ValueListenableBuilder` with
  gating, taking exactly the same parameters (`valueListenable`,
  `builder: (context, value, child)`, `child`) plus an optional `visible:`.
  Switching from `ValueListenableBuilder` only changes the class name. A single
  listenable used to have only the `.build` shorthand, while 2 to 10 had
  `ValueListenableBuilder2` … `10`.
- `.build` on a single listenable is now shorthand for
  `GatedValueListenableBuilder`. Its behaviour is unchanged.
- The README leads with the widgets and lists `.build` as an optional
  shorthand.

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
