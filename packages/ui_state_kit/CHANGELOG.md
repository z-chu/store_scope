## 0.1.0

- First release.
- `UiState<T>`: sealed `UiInitial` / `UiLoading` / `UiSuccess` / `UiFailure`,
  with `hasValue`, `isRefreshing`, `valueOrFallback`, `requireValue`,
  `mapValue` and `buildWidget`.
- `UiStateNotifier<T>`: `run` / `push` / `cancel` / `reset`, last started
  wins, results landing after `dispose` are discarded. Global
  `onErrorObserver` and `cancellationTest` hooks.
- `UiPagedController` (cursor) and `UiPageNumberController` (page number).
- `UiData<R, U>`.
