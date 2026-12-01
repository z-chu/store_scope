import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ui_state_notifier.dart';

/// One page returned by a cursor-based API.
class CursorPageResult<T, C> {
  /// The items on this page.
  final List<T> items;

  /// The cursor for the next page; **null means there are no more pages**.
  final C? nextCursor;

  const CursorPageResult({required this.items, this.nextCursor});
}

/// Cursor-based pagination built from three listenables — it adds no states
/// to `UiState`.
///
/// The controller itself is **not** a `Listenable`. Listen to its parts:
///
/// - [listState]: the whole list — first-load skeleton, pull-to-refresh,
///   first-load failure, success.
/// - [loadMoreState]: the "load more" request, for the footer only.
///   `UiInitial` = idle, `UiLoading` = footer spinner, `UiFailure` = footer
///   error with retry.
/// - [hasMore]: whether there is another page (for a "no more items" footer).
///
/// A failed first load and a failed "load more" land in different states, so
/// the UI never has to tell them apart.
///
/// Nothing loads automatically: call [refresh] once from the owner (e.g. a
/// view model's init), and forward [dispose]. For page numbers, use
/// [UiPageNumberController].
class UiPagedController<T, C> {
  final UiStateNotifier<List<T>> listState = UiStateNotifier();

  final UiStateNotifier<void> loadMoreState = UiStateNotifier();

  final ValueNotifier<bool> hasMore = ValueNotifier(true);

  /// Fetches one page. **A null cursor means the first page**; if the data
  /// source keeps its own cursor or de-duplication set, reset it then.
  final Future<CursorPageResult<T, C>> Function(C? cursor) fetchPage;

  UiPagedController({required this.fetchPage});

  C? _cursor;

  /// Bumped by every refresh, to discard the side effects of requests that
  /// started before it.
  int _generation = 0;

  /// First load, pull-to-refresh, and retry after a failed first load.
  Future<void> refresh() async {
    final gen = ++_generation;
    loadMoreState.reset(); // footer back to idle; cancels a pending load more
    await listState.run(() async {
      final result = await fetchPage(null);
      // The epoch in run() only guards the state it writes, not side effects
      // inside this closure — a late, stale refresh must not rewind the cursor
      // or hasMore.
      if (gen == _generation) {
        _cursor = result.nextCursor;
        hasMore.value = result.nextCursor != null;
      }
      return result.items;
    });
  }

  /// Loads the next page (e.g. when scrolled to the bottom). The footer's
  /// retry button uses `UiFailure.retry`, which is wired up automatically.
  Future<void> loadMore() async {
    if (!hasMore.value) return;
    if (loadMoreState.value.isLoading) return; // already loading more
    // A first load or refresh is in flight: wait for it rather than dropping
    // this call. Dropping it would swallow the request, and the caller (a
    // scroll listener) won't retry: the user is already at the bottom, so no
    // new scroll event will fire and the list would be stuck. With a short
    // first page this happens every time.
    if (listState.value.isLoading) await _waitListSettled();
    if (_disposed) return;
    if (!listState.value.isSuccess) return; // refresh failed or was cancelled
    // The state may have changed while waiting; check again.
    if (!hasMore.value) return;
    if (loadMoreState.value.isLoading) return;
    final gen = _generation; // must be read after waiting
    await loadMoreState.run(() async {
      final result = await fetchPage(_cursor);
      if (gen != _generation) return; // refreshed meanwhile: discard the page
      _cursor = result.nextCursor;
      hasMore.value = result.nextCursor != null;
      final old = listState.value.valueOrFallback ?? const [];
      // A new List instance is required for listeners to be notified.
      listState.push([...old, ...result.items]);
    });
  }

  /// Completes when [listState] leaves the loading state.
  Future<void> _waitListSettled() {
    if (!listState.value.isLoading) return Future.value();
    final completer = _listSettled ??= Completer<void>();
    void listener() {
      if (listState.value.isLoading) return;
      listState.removeListener(listener);
      if (!completer.isCompleted) completer.complete();
      if (identical(_listSettled, completer)) _listSettled = null;
    }

    listState.addListener(listener);
    return completer.future;
  }

  Completer<void>? _listSettled;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    // Release a loadMore() still waiting for the refresh, or its caller's
    // await would hang forever.
    if (_listSettled?.isCompleted == false) _listSettled!.complete();
    _listSettled = null;
    listState.dispose();
    loadMoreState.dispose();
    hasMore.dispose();
  }
}

/// One page returned by a page-number API.
class PageResult<T> {
  final List<T> items;

  /// Whether there are more pages after this one.
  final bool hasMore;

  const PageResult({required this.items, required this.hasMore});
}

/// Page-number pagination. **Pages start at 1**; if your API starts at 0,
/// subtract 1 inside [fetchPage].
///
/// A thin wrapper over [UiPagedController] with the page number as the
/// cursor: same three listenables, same [refresh] / [loadMore] behaviour.
class UiPageNumberController<T> {
  final UiPagedController<T, int> _inner;

  UiPageNumberController({
    required Future<PageResult<T>> Function(int page) fetchPage,
  }) : _inner = UiPagedController(
         fetchPage: (cursor) async {
           final page = cursor ?? 1; // null = first page
           final result = await fetchPage(page);
           return CursorPageResult(
             items: result.items,
             nextCursor: result.hasMore ? page + 1 : null,
           );
         },
       );

  UiStateNotifier<List<T>> get listState => _inner.listState;
  UiStateNotifier<void> get loadMoreState => _inner.loadMoreState;
  ValueNotifier<bool> get hasMore => _inner.hasMore;

  Future<void> refresh() => _inner.refresh();
  Future<void> loadMore() => _inner.loadMore();
  void dispose() => _inner.dispose();
}
