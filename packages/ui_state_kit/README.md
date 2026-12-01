# ui_state_kit

[![pub package](https://img.shields.io/pub/v/ui_state_kit.svg)](https://pub.dev/packages/ui_state_kit)

One type, `UiState`, for the state of an async request: not started, loading,
succeeded or failed. Refreshes and failures can carry the previous result, so
the page doesn't flash empty. It also provides `UiStateNotifier`, which sends
the request, sets the states and handles races for you, and two pagination
controllers.

It depends only on Flutter.

> 中文文档：[README.zh-CN.md](README.zh-CN.md)

```yaml
dependencies:
  ui_state_kit: ^0.1.0
```

## Contents

1. [The four states](#1-the-four-states)
2. [Setting the state by hand](#2-setting-the-state-by-hand)
3. [Keeping the previous result](#3-keeping-the-previous-result)
4. [Showing it on a page](#4-showing-it-on-a-page)
5. [Less code with UiStateNotifier](#5-less-code-with-uistatenotifier)
6. [Cancel, push and reset](#6-cancel-push-and-reset)
7. [Setup at app start](#7-setup-at-app-start)
8. [Transforming and other helpers](#8-transforming-and-other-helpers)
9. [Pagination](#9-pagination)
10. [UiData](#10-uidata)
11. [Equality](#11-equality)
12. [API at a glance](#12-api-at-a-glance)

## 1. The four states

A request is always in one of these states:

| State | Meaning | Carries |
|---|---|---|
| `UiInitial()` | nothing requested yet | nothing |
| `UiLoading()` | the request is in flight | optionally the previous data `fallback`, and a `canceler` |
| `UiSuccess(value)` | the request succeeded | the data `value` |
| `UiFailure(error)` | the request failed | the `error`, `stackTrace`, a `retry` callback, the previous data `fallback` |

Together they form `UiState<T>`, where `T` is the type of the data. Use a
non-nullable `T`; express "no data" with an empty list or a dedicated empty
object.

## 2. Setting the state by hand

Put a `UiState` in a plain `ValueNotifier`. When you send a request, set the
states in order: loading first, then success if it returns, or failure if it
throws.

```dart
final fruits = ValueNotifier<UiState<List<String>>>(const UiInitial());

Future<void> load() async {
  fruits.value = const UiLoading();
  try {
    final list = await api.fetchFruits();
    fruits.value = UiSuccess(list);
  } catch (error, stackTrace) {
    fruits.value = UiFailure(error, stackTrace: stackTrace, retry: load);
  }
}
```

`retry: load` stores how to retry inside the failure, so the page's retry
button just calls it, without knowing where the data comes from.

## 3. Keeping the previous result

If a refresh sets the state to a plain `UiLoading()`, the page swaps the list
for a spinner and brings it back when the new data arrives: it flashes. A
failed refresh is worse: the list is gone and only an error is left.

`UiLoading` and `UiFailure` can both carry a `fallback`: the data from the last
successful request.

```dart
Future<void> refresh() async {
  final old = fruits.value.valueOrFallback; // what's on screen now, or null

  fruits.value = UiLoading(fallback: old);
  try {
    final list = await api.fetchFruits();
    fruits.value = UiSuccess(list);
  } catch (error, stackTrace) {
    fruits.value = UiFailure(
      error,
      stackTrace: stackTrace,
      retry: refresh,
      fallback: old,
    );
  }
}
```

Read it with these properties, which work on every state:

| Property | Meaning |
|---|---|
| `hasValue` | whether there is data to show: the success `value`, or the `fallback` carried while loading or after a failure |
| `valueOrFallback` | the data to show, or `null` |
| `requireValue` | the data to show; throws a `StateError` if there is none. It follows the same rule as `hasValue`, so `if (state.hasValue) state.requireValue` never throws |
| `isRefreshing` | whether this is loading with old data |
| `value` | set only on `UiSuccess`; `null` on the others |
| `fallback` | set only on `UiLoading` and `UiFailure`, if at all |

To ask "is there data?", use `hasValue`, not `value != null`: `value` is
always `null` while loading or after a failure, and the check doesn't work for
`UiState<void>`.

## 4. Showing it on a page

Listen to the `ValueNotifier` with Flutter's `ValueListenableBuilder`. The
most direct way is a series of `if`s:

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: fruits,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const CircularProgressIndicator();
    }
    if (state is UiFailure<List<String>>) {
      return TextButton(onPressed: state.retry, child: const Text('Retry'));
    }
    if (state.isSuccess) {
      return FruitList(state.value!);
    }
    return const SizedBox(); // not started
  },
)
```

**With the previous result:** show the data whenever there is some, and add a
thin progress bar or an error message depending on the state:

```dart
builder: (context, state, child) {
  if (!state.hasValue) {
    // first load, no data at all yet
    if (state is UiFailure<List<String>>) {
      return TextButton(onPressed: state.retry, child: const Text('Retry'));
    }
    return const CircularProgressIndicator();
  }

  return Column(
    children: [
      if (state.isRefreshing) const LinearProgressIndicator(),
      if (state is UiFailure<List<String>>)
        Text('Refresh failed: ${state.error}'),
      Expanded(child: FruitList(state.requireValue)),
    ],
  );
}
```

**With `switch`:** `UiState` is a sealed class, so in a `switch` expression the
compiler reports any state you forgot:

```dart
builder: (context, state, child) => switch (state) {
  UiInitial() => const SizedBox(),
  UiLoading() => const CircularProgressIndicator(),
  UiSuccess(:final value) => FruitList(value),
  UiFailure(:final error, :final retry) => TextButton(
    onPressed: retry,
    child: Text('Failed: $error. Tap to retry'),
  ),
}
```

**With `buildWidget`:** the same with callbacks, if you prefer them. Without
`onInitial` it shows an empty box:

```dart
builder: (context, state, child) => state.buildWidget(
  onLoading: (loading) => const CircularProgressIndicator(),
  onSuccess: (success) => FruitList(success.value),
  onFailure: (failure) => TextButton(
    onPressed: failure.retry,
    child: const Text('Retry'),
  ),
)
```

They all do the same thing; pick the one that reads best to you.

## 5. Less code with UiStateNotifier

The code in sections 2 and 3 has to be written for every request, and it has a
gap: if the user refreshes twice and the first request comes back after the
second, the old data overwrites the new.

`UiStateNotifier` is a `ValueNotifier<UiState<T>>` whose `run` method does
the steps from section 3 and closes that gap:

```dart
final fruits = UiStateNotifier<List<String>>();

void load() {
  fruits.run(() => api.fetchFruits());
}
```

`run`:

1. sets `UiLoading`, carrying the current data as `fallback`;
2. calls the function you passed;
3. sets `UiSuccess` on success; on an exception, sets `UiFailure` with the
   `stackTrace`, the `fallback`, and a `retry` that runs this request again;
4. discards the result if `run` (or `push`, `cancel`, `reset`) was called
   again before it came back. An old, slow request can never overwrite newer
   data.

To drop the old data instead, pass `keepValue: false`:

```dart
fruits.run(() => api.fetchFruits(), keepValue: false);
```

Since it is a `ValueNotifier`, every page pattern from section 4 works with it
as is. Call `dispose()` when you're done, as with any `ValueNotifier`; results
arriving after `dispose()` are ignored without errors.

**With `UiStateNotifier`, don't write `fruits.value = …` yourself.** Assigning
doesn't invalidate the request in flight, which overwrites your value as soon
as it returns. Change the state only through the methods in section 6.

## 6. Cancel, push and reset

| Method | What it does |
|---|---|
| `run(task)` | sends a request, cancelling the previous one if it's still in flight |
| `push(value)` | sets success with new data right away, e.g. from a WebSocket; the request in flight is discarded |
| `cancel()` | cancels the request in flight: back to `UiSuccess(old data)` if there was some, otherwise to `UiInitial`. Does nothing when not loading |
| `reset()` | back to `UiInitial` from any state; the request in flight is discarded. Useful to clear a leftover failure |

**Actually stopping the network request.** "Discarding" only throws the
result away; the request itself keeps running. To stop it, hand `run` a way to
cancel it through `onCancel`. With dio's `CancelToken`:

```dart
CancelToken? token;

fruits.run(
  () {
    token = CancelToken(); // a new one for every request
    return api.fetchFruits(cancelToken: token);
  },
  onCancel: () {
    token?.cancel();
  },
);
```

`retry` reuses `onCancel` as is, so create the `CancelToken` inside the
request function like this, one per request.

**Cancelling from the page.** The `UiLoading` set by `run` comes with a
`canceler`, so the page can cancel without knowing how the request was sent:

```dart
if (state is UiLoading<List<String>>) {
  return TextButton(onPressed: state.cancel, child: const Text('Cancel'));
}
```

## 7. Setup at app start

Two optional global hooks, set once in `main`:

```dart
void main() {
  // Called whenever a request fails into UiFailure, e.g. to log or report it.
  UiStateNotifier.onErrorObserver = (error, stackTrace) {
    print('Request failed: $error');
  };

  // Which errors mean "the request was cancelled". Matching errors don't
  // become a UiFailure; the state goes back to the old data or UiInitial.
  // With dio:
  UiStateNotifier.cancellationTest = (error) {
    return error is DioException && error.type == DioExceptionType.cancel;
  };

  runApp(const MyApp());
}
```

## 8. Transforming and other helpers

**`mapValue`** turns a `UiState<A>` into a `UiState<B>`, keeping the state and
what it carries (`fallback`, `error`, `retry`, `canceler`) and transforming
only the data. Handy for turning raw API data into what the page shows:

```dart
final UiState<List<String>> names = state.mapValue(
  (users) => users.map((u) => u.name).toList(),
);
```

**`updateIfEmpty`** sets a new state only when there is no data to show yet,
e.g. to show cached data first:

```dart
fruits.updateIfEmpty(() => UiSuccess(cachedFruits));
```

It assigns `value` directly, so on a `UiStateNotifier` call it only when no
request is in flight.

**Static factories:** `UiState.initial()`, `UiState.loading(...)`,
`UiState.success(value)`, `UiState.failure(error, ...)` return a `UiState<T>`
and are equivalent to the constructors.

## 9. Pagination

`UiPageNumberController` pages by number, starting at 1:

```dart
final pages = UiPageNumberController<String>(
  fetchPage: (page) async {
    final result = await api.fetchFruits(page: page);
    return PageResult(items: result.items, hasMore: result.hasMore);
  },
);

pages.refresh();  // load the first page (also for pull-to-refresh)
pages.loadMore(); // load the next page, e.g. when scrolled to the bottom
```

For a cursor-based API, use `UiPagedController`. A `null` cursor means the
first page; return a `CursorPageResult` whose `nextCursor` is `null` when
there are no more pages:

```dart
final pages = UiPagedController<String, String>(
  fetchPage: (cursor) async {
    final result = await api.fetchFruits(after: cursor);
    return CursorPageResult(items: result.items, nextCursor: result.next);
  },
);
```

Both controllers expose three things to listen to:

| Field | Type | Use it for |
|---|---|---|
| `listState` | `UiStateNotifier<List<T>>` | the whole list: first load, pull-to-refresh, first-load failure, items |
| `loadMoreState` | `UiStateNotifier<void>` | the footer: `UiInitial` is idle, `UiLoading` shows a spinner, `UiFailure` shows an error and retry button |
| `hasMore` | `ValueNotifier<bool>` | a "no more items" footer |

A failed first load and a failed "load more" land in `listState` and
`loadMoreState` respectively, so the page never has to tell them apart.

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: pages.listState,
  builder: (context, state, child) {
    if (!state.hasValue) {
      if (state is UiFailure<List<String>>) {
        return TextButton(onPressed: state.retry, child: const Text('Retry'));
      }
      return const CircularProgressIndicator();
    }
    return ListView(
      children: [for (final item in state.requireValue) Text(item)],
    );
  },
)
```

A few notes:

- The controllers don't load by themselves: call `refresh()` the first time,
  and `dispose()` when you're done.
- `loadMore()` called while a refresh is in flight isn't dropped; it waits
  for the refresh and then loads the next page. The user is already at the
  bottom of the list, so no new scroll event would trigger it again, and
  dropping it would leave the list stuck.
- A refresh discards any "load more" in flight; the old page that comes back
  isn't appended to the new list.

## 10. UiData

`UiData<R, U>` keeps the raw data next to the UI data derived from it, so a
tap on a row can still reach the original object:

```dart
final rows = users
    .map((user) => UiData.from(raw: user, transform: (u) => '${u.name} (${u.age})'))
    .toList();

rows.uiModels; // the text the list shows
rows.raws;     // the original User objects
```

## 11. Equality

A `ValueNotifier` only notifies when the new value isn't equal to the old one,
so equality decides whether the page rebuilds:

- `UiInitial`s of the same type are always equal.
- `UiLoading` compares only `fallback`; `UiFailure` compares only `error` and
  `fallback`. Callbacks (`canceler`, `retry`) are left out: each emission
  carries a new closure, so including them would make states never equal.
- `UiSuccess` deliberately has no `==` override; it compares by identity. The
  data is often a large list, and comparing it element by element would cost
  more than the rebuild it saves.

## 12. API at a glance

| | |
|---|---|
| `UiInitial()` / `UiLoading({fallback, canceler})` / `UiSuccess(value)` / `UiFailure(error, {stackTrace, retry, fallback})` | the four states |
| `isInitial` / `isLoading` / `isSuccess` / `isFailure` | which state |
| `hasValue` / `valueOrFallback` / `requireValue` / `isRefreshing` | reading the data to show |
| `value` / `fallback` | the success data / the carried old data |
| `mapValue(f)` / `buildWidget(...)` | transform the data / build a widget per state |
| `UiLoading.cancel()` | calls `canceler` |
| `UiStateNotifier.run(task, {keepValue, onCancel})` | send a request and set the states |
| `push(value)` / `cancel()` / `reset()` | push new data / cancel / reset |
| `UiStateNotifier.onErrorObserver` / `cancellationTest` | global hooks |
| `updateIfEmpty(() => state)` | set only when there's no data |
| `UiPageNumberController` / `UiPagedController` | page-number / cursor pagination |
| `UiData` / `raws` / `uiModels` | raw data and UI data |

A runnable example is in [`example/`](example).

## License

[MIT](LICENSE)
