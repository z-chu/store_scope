# ui_state

[![pub package](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state)

A small package for the state of an async request in Flutter: not started,
loading, succeeded, or failed. It also runs the request for you and makes sure
an old, slow response never overwrites a newer one.

It depends only on Flutter.

> 中文文档：[README.zh-CN.md](README.zh-CN.md)

```yaml
dependencies:
  ui_state: ^0.1.0
```

## The four states

A request is always in one of these states:

| State | Meaning |
|---|---|
| `UiInitial` | nothing has been requested yet |
| `UiLoading` | the request is in flight |
| `UiSuccess` | the request succeeded; the data is in `value` |
| `UiFailure` | the request failed; the error is in `error` |

Together they form the type `UiState<T>`, where `T` is the type of the data.

## Loading a list

Create a `UiStateNotifier` and call `run` with the function that loads the
data:

```dart
final fruits = UiStateNotifier<List<String>>();

void load() {
  fruits.run(() => api.fetchFruits());
}
```

`run` does three things:

1. sets the state to `UiLoading`;
2. calls `api.fetchFruits()`;
3. sets the state to `UiSuccess` with the result, or to `UiFailure` if it
   threw.

`UiStateNotifier` is a `ValueNotifier`, so the page listens to it with
Flutter's `ValueListenableBuilder`:

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: fruits,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const CircularProgressIndicator();
    }
    if (state.isFailure) {
      return TextButton(onPressed: load, child: const Text('Retry'));
    }
    if (state.isSuccess) {
      final items = state.value!;
      return ListView(
        children: [for (final item in items) ListTile(title: Text(item))],
      );
    }
    return const SizedBox(); // UiInitial: nothing requested yet
  },
)
```

Dispose the notifier when you're done with it, like any `ValueNotifier`:

```dart
fruits.dispose();
```

A complete, runnable version is in [`example/`](example).

## Keeping the old list while refreshing

When you call `run` again, the current data is kept while the new request is
in flight. `state.hasValue` tells you whether there is data to show, and
`state.valueOrFallback` gives it to you:

```dart
if (state.isLoading && state.hasValue) {
  // Refreshing: keep showing the old list, with a small progress bar on top.
  final items = state.valueOrFallback!;
  ...
}
```

If the refresh fails, the old data is still there in the same way.

## Showing the error

On failure, the state is a `UiFailure`, which holds the error:

```dart
if (state is UiFailure<List<String>>) {
  return Text('Failed: ${state.error}');
}
```

## Changing the state

Change the state only through these four methods. Don't assign
`fruits.value = …` yourself.

| Method | What it does |
|---|---|
| `run(task)` | starts a request |
| `push(value)` | sets new data right away, e.g. from a WebSocket |
| `cancel()` | cancels the request in flight and goes back to the previous data (or to `UiInitial` if there was none) |
| `reset()` | goes back to `UiInitial` |

Each of them also cancels the request that is in flight. Its result is thrown
away when it arrives, so this can't happen:

1. `run` starts request A (slow);
2. `run` starts request B (fast); B's data is shown;
3. A finishes and overwrites B's newer data.

The same goes for a response that arrives after `dispose()`: it is ignored.

## Setup at app start (optional)

Two static hooks, set once in `main`:

```dart
void main() {
  // Called with every error that ends up as a UiFailure, e.g. to log it.
  UiStateNotifier.onErrorObserver = (error, stackTrace) {
    print('Request failed: $error');
  };

  // Errors that mean "the request was cancelled" don't become a UiFailure.
  // With dio, for example:
  UiStateNotifier.cancellationTest = (error) {
    return error is DioException && error.type == DioExceptionType.cancel;
  };

  runApp(const MyApp());
}
```

## Pagination

`UiPageNumberController` loads a list page by page. Pages start at 1:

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

It gives you three things to listen to:

| Field | Type | Use it for |
|---|---|---|
| `listState` | `UiStateNotifier<List<T>>` | the list itself: loading, items, or error |
| `loadMoreState` | `UiStateNotifier<void>` | the footer: a spinner while loading more, a retry button if it failed |
| `hasMore` | `ValueNotifier<bool>` | a "no more items" footer |

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: pages.listState,
  builder: (context, state, child) {
    if (state.isLoading && !state.hasValue) {
      return const CircularProgressIndicator();
    }
    if (state.isFailure && !state.hasValue) {
      return TextButton(onPressed: pages.refresh, child: const Text('Retry'));
    }
    final items = state.valueOrFallback ?? [];
    return ListView(children: [for (final item in items) Text(item)]);
  },
)
```

Call `pages.dispose()` when you're done. If your API uses a cursor instead of
page numbers, use `UiPagedController` with `CursorPageResult`.

## License

[MIT](LICENSE)
