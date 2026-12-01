# ui_state

[![pub package](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state)

The state of async UI as a sealed type — `UiInitial`, `UiLoading`,
`UiSuccess`, `UiFailure` — and a `ValueNotifier` that runs requests for you:
loading, success, failure, cancel and retry, with no race between an old
response and a newer one. Plus cursor and page-number pagination built on the
same pieces.

It is part of the [store_scope](https://github.com/z-chu/store_scope) family,
but depends only on Flutter.

```yaml
dependencies:
  ui_state: ^0.1.0
```

## `UiState`

```dart
sealed class UiState<T>
  UiInitial<T>()                                     // nothing requested yet
  UiLoading<T>({fallback, canceler})                 // in flight
  UiSuccess<T>(value)                                // done
  UiFailure<T>(error, {stackTrace, retry, fallback}) // failed
```

`fallback` is the previous data, carried while refreshing or after a failed
refresh, so the screen doesn't go blank. Use a non-nullable `T`, and ask
`hasValue` — not `value != null` — whether there is something to show.

| Getter | Meaning |
|---|---|
| `hasValue` | there is data to show (success value or fallback) |
| `valueOrFallback` | that data, or null |
| `requireValue` | that data; throws if there is none |
| `isRefreshing` | loading over existing data (small spinner, not a skeleton) |
| `isInitial`, `isLoading`, `isSuccess`, `isFailure` | the state |

Render it with a `switch`, so the compiler checks every state is handled:

```dart
switch (state) {
  UiInitial() => const SizedBox.shrink(),
  UiLoading(fallback: null) => const LoadingSkeleton(),
  UiLoading(fallback: final items?) => ItemList(items, refreshing: true),
  UiSuccess(:final value) => ItemList(value),
  UiFailure(fallback: final items?) => ItemList(items),
  UiFailure(:final error, :final retry) => ErrorRetry(error, onRetry: retry),
}
```

`state.buildWidget(onLoading: …, onSuccess: …, onFailure: …)` does the same
with callbacks, and `state.mapValue(toViewData)` turns a `UiState<Raw>` into a
`UiState<ViewData>`, keeping everything else.

Equality compares data, never callbacks: two `UiLoading`s with the same
fallback are equal whatever their `canceler`. `UiSuccess` deliberately has no
`==` (comparing large lists element by element would cost more than the
rebuild it saves).

## `UiStateNotifier`

A `ValueNotifier<UiState<T>>` that runs requests:

```dart
class ItemsViewModel {
  final items = UiStateNotifier<List<Item>>();

  Future<void> load() => items.run(api.fetchItems);

  void dispose() => items.dispose();
}
```

`run(task)` sets `UiLoading` (keeping the current data as fallback; pass
`keepValue: false` to drop it), then `UiSuccess` or `UiFailure`. The failure
comes with a ready-made `retry`, and `UiLoading` with a `canceler`, so the UI
can retry or cancel without knowing where the data comes from.

### Who wins

Change the state only through these four methods:

| Method | Does |
|---|---|
| `run(task)` | starts a request; cancels the one in flight |
| `push(value)` | sets fresh data now (e.g. from a WebSocket); cancels the request in flight |
| `cancel()` | cancels the request in flight; back to the fallback data, or `UiInitial` |
| `reset()` | back to `UiInitial`, whatever the state; cancels the request in flight |

**The last one started wins.** A request's result is discarded if any of
these was called after it started — so a slow, old response can never land on
top of newer data, and a push always beats a poll. Results that land after
`dispose()` are discarded too.

**Don't assign `value` directly.** It doesn't invalidate the request in
flight, which will overwrite whatever you assigned as soon as it lands.

To cancel the underlying request, pass `onCancel`. `retry` reuses it, so
create cancel tokens inside the task:

```dart
CancelToken? token;
items.run(
  () => api.fetchItems(cancelToken: token = CancelToken()),
  onCancel: () => token?.cancel(),
);
```

### Wiring once at app start

```dart
void main() {
  // Every failure that ends up in a UiFailure.
  UiStateNotifier.onErrorObserver = (e, st) => logger.error(e, st);

  // Errors that mean "cancelled": run() ends quietly instead of failing.
  UiStateNotifier.cancellationTest =
      (e) => e is DioException && e.type == DioExceptionType.cancel;

  runApp(const App());
}
```

## Listening on a page

ui_state doesn't listen to anything itself; use any `ValueListenable`
builder. With [listenable_kit](https://pub.dev/packages/listenable_kit),
`.build` plus a `switch` reads well and is **gated by visibility**: it stops
listening while the page is off screen and rebuilds once when it is back.

```dart
vm.items.build((state) => switch (state) {
  UiLoading() => const LoadingSkeleton(),
  UiSuccess(:final value) => ItemList(value),
  UiFailure(:final retry) => ErrorRetry(onRetry: retry),
  UiInitial() => const SizedBox.shrink(),
})
```

Flutter's own `ValueListenableBuilder` works just as well, without gating:

```dart
ValueListenableBuilder(
  valueListenable: vm.items,
  builder: (context, state, _) => switch (state) { … },
)
```

## Pagination

`UiPagedController<T, C>` (cursor) and `UiPageNumberController<T>` (pages
from 1) don't add states — they combine three listenables:

| Listen to | For |
|---|---|
| `listState` | the whole list: first-load skeleton, refresh, first-load failure, items |
| `loadMoreState` | the footer: idle, spinner, or error with retry |
| `hasMore` | a "no more items" footer |

A failed first load and a failed "load more" land in different states, so the
UI never has to tell them apart.

```dart
final paged = UiPageNumberController<Item>(
  fetchPage: (page) async {
    final res = await api.items(page: page);
    return PageResult(items: res.items, hasMore: res.hasNext);
  },
);

paged.refresh();  // first load and pull-to-refresh
paged.loadMore(); // when scrolled to the bottom
```

A cursor API returns `CursorPageResult(items: …, nextCursor: …)`; a null
`nextCursor` means there are no more pages. Nothing loads automatically: call
`refresh()` once from the owner, and forward `dispose()`.

`loadMore()` called while a refresh is in flight waits for it instead of being
dropped — the user is already at the bottom, and no new scroll event would
retry it.

## `UiData`

`UiData<R, U>` keeps the raw data next to the UI model derived from it, so an
action on a row can still reach the original item:

```dart
final rows = items.map((i) => UiData.from(raw: i, transform: toRowModel)).toList();
rows.uiModels; // what the list renders
rows.raws;     // the originals
```

## License

[MIT](LICENSE)
