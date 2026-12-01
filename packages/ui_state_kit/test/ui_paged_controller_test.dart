import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ui_state_kit/ui_state_kit.dart';

/// A scriptable page source (cursor = pages loaded so far, null = first page).
/// Records every cursor it receives, can hold calls until released, and can fail once.
class _FakeSource {
  final calls = <int?>[];
  final _pending = <Completer<CursorPageResult<String, int>>?>[];

  /// 2 items per page, [totalPages] pages.
  int totalPages = 3;

  /// When true, calls hang until [completeCall] releases them.
  bool manual = false;

  Object? errorOnce;

  Future<CursorPageResult<String, int>> fetch(int? cursor) {
    calls.add(cursor);
    if (manual) {
      final c = Completer<CursorPageResult<String, int>>();
      _pending.add(c);
      return c.future;
    }
    _pending.add(null);
    final err = errorOnce;
    if (err != null) {
      errorOnce = null;
      return Future.error(err);
    }
    return Future.value(_result(cursor));
  }

  CursorPageResult<String, int> _result(int? cursor) {
    final page = (cursor ?? 0) + 1;
    return CursorPageResult(
      items: ['p$page-a', 'p$page-b'],
      nextCursor: page < totalPages ? page : null,
    );
  }

  /// Releases call number [callIndex] (0-based) with data for the cursor it received.
  void completeCall(int callIndex) =>
      _pending[callIndex]!.complete(_result(calls[callIndex]));
}

void main() {
  group('refresh', () {
    test(
      'success: sets the list and hasMore; the next loadMore uses the cursor',
      () async {
        final src = _FakeSource();
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);

        await paged.refresh();
        expect(paged.listState.value.value, ['p1-a', 'p1-b']);
        expect(paged.hasMore.value, true);
        expect(paged.loadMoreState.value, const UiInitial<void>());

        await paged.loadMore();
        expect(src.calls, [null, 1]);
        paged.dispose();
      },
    );

    test('failure: listState becomes UiFailure and retry re-runs it', () async {
      final src = _FakeSource()..errorOnce = Exception('boom');
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);

      await paged.refresh();
      final failure = paged.listState.value;
      expect(failure, isA<UiFailure<List<String>>>());

      (failure as UiFailure<List<String>>).retry!();
      await pumpEventQueue();
      expect(paged.listState.value.value, ['p1-a', 'p1-b']);
      paged.dispose();
    });

    test('refresh keeps the old list as a fallback (isRefreshing)', () async {
      final src = _FakeSource();
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);
      await paged.refresh();

      src.manual = true;
      final second = paged.refresh();
      expect(paged.listState.value.isRefreshing, true);
      expect(paged.listState.value.valueOrFallback, ['p1-a', 'p1-b']);
      src.completeCall(1); // call 0 is the first load, call 1 this refresh
      await second;
      paged.dispose();
    });

    test('refresh resets hasMore after it became false', () async {
      final src = _FakeSource()..totalPages = 1;
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);
      await paged.refresh();
      expect(paged.hasMore.value, false);

      src.totalPages = 3;
      await paged.refresh();
      expect(paged.hasMore.value, true);
      paged.dispose();
    });

    test('refresh clears a leftover footer UiFailure', () async {
      final src = _FakeSource();
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);
      await paged.refresh();

      src.errorOnce = Exception('net');
      await paged.loadMore();
      expect(paged.loadMoreState.value, isA<UiFailure<void>>());

      await paged.refresh();
      expect(paged.loadMoreState.value, const UiInitial<void>());
      paged.dispose();
    });
  });

  group('loadMore', () {
    test('appends into a new List instance and advances the cursor', () async {
      final src = _FakeSource();
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);
      await paged.refresh();
      final before = paged.listState.value.value;

      await paged.loadMore();
      final after = paged.listState.value.value;
      expect(after, ['p1-a', 'p1-b', 'p2-a', 'p2-b']);
      expect(identical(before, after), false);

      await paged.loadMore();
      expect(paged.listState.value.value, hasLength(6));
      expect(paged.hasMore.value, false); // page 3 is the last
      paged.dispose();
    });

    test('guards: no more pages / already loading / list not loaded', () async {
      final src = _FakeSource()..totalPages = 1;
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);

      await paged.loadMore(); // the list was never loaded (Initial)
      expect(src.calls, isEmpty);

      await paged.refresh();
      await paged.loadMore(); // hasMore=false
      expect(src.calls, [null]);

      src.totalPages = 3;
      await paged.refresh();
      src.manual = true;
      final first = paged.loadMore();
      final reentrant = paged.loadMore(); // re-entrant call while loading
      src.completeCall(
        2,
      ); // calls 0/1 are the two refreshes, call 2 the next page
      await Future.wait([first, reentrant]);
      expect(src.calls, [
        null,
        null,
        1,
      ]); // the next page was requested only once
      paged.dispose();
    });

    test(
      'failure: the footer becomes UiFailure, the list is untouched; retry refetches the same cursor and appends',
      () async {
        final src = _FakeSource();
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);
        await paged.refresh();

        src.errorOnce = Exception('net');
        await paged.loadMore();
        expect(paged.loadMoreState.value, isA<UiFailure<void>>());
        expect(
          paged.listState.value.value,
          hasLength(2),
        ); // the list is untouched

        (paged.loadMoreState.value as UiFailure<void>).retry!();
        await pumpEventQueue();
        expect(
          paged.listState.value.value,
          hasLength(4),
        ); // the same page was refetched
        expect(src.calls, [null, 1, 1]);
        paged.dispose();
      },
    );
  });

  group('refresh × loadMore races', () {
    test(
      'refresh during loadMore: the old page is not appended and the footer goes idle',
      () async {
        final src = _FakeSource();
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);
        await paged.refresh();

        src.manual = true;
        final more = paged.loadMore(); // next page in flight (call 1)
        final second = paged.refresh(); // refresh meanwhile (call 2)
        expect(paged.loadMoreState.value, const UiInitial<void>());

        src.completeCall(2); // the refresh lands first
        await second;
        src.completeCall(1); // the old next page lands late
        await more;

        expect(paged.listState.value.value, ['p1-a', 'p1-b']); // not appended
        expect(paged.loadMoreState.value, const UiInitial<void>());

        // bookkeeping untouched by the old page: the next loadMore still uses cursor 1
        src.manual = false;
        await paged.loadMore();
        expect(src.calls.last, 1);
        paged.dispose();
      },
    );

    test('a late, stale refresh does not rewind the cursor or hasMore', () async {
      final src = _FakeSource()..manual = true;
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);

      final slow = paged.refresh(); // refresh #1 (call 0) hangs
      final fast = paged.refresh(); // refresh #2 (call 1) in flight
      src.completeCall(1); // release refresh #2 only
      await fast;

      final more = paged.loadMore(); // next page (call 2)
      src.completeCall(2);
      await more;
      expect(paged.listState.value.value, hasLength(4)); // cursor is now 2

      src.completeCall(0); // refresh #1 lands late
      await slow;

      // side effects discarded: the cursor wasn't rewound to 1, so page 3 comes next, not page 2 again
      src.manual = false;
      await paged.loadMore();
      expect(src.calls.last, 2);
      expect(
        paged.listState.value.value,
        hasLength(6),
      ); // nothing appended twice
      paged.dispose();
    });
  });

  group('UiPageNumberController', () {
    test('pages 1, 2, 3, then stops when hasMore is false', () async {
      final pages = <int>[];
      final paged = UiPageNumberController<String>(
        fetchPage: (page) async {
          pages.add(page);
          return PageResult(items: ['p$page'], hasMore: page < 3);
        },
      );

      await paged.refresh();
      await paged.loadMore();
      await paged.loadMore();
      expect(pages, [1, 2, 3]);
      expect(paged.hasMore.value, false);
      expect(paged.listState.value.value, ['p1', 'p2', 'p3']);

      await paged.loadMore(); // no more requests
      expect(pages, [1, 2, 3]);

      await paged.refresh(); // starts over from page 1
      expect(pages, [1, 2, 3, 1]);
      expect(paged.hasMore.value, true);
      paged.dispose();
    });
  });

  group('loadMore while a refresh is in flight', () {
    test(
      'is not dropped: waits for the refresh, then loads (the footer would never retry, so dropping it would leave the list stuck)',
      () async {
        final src = _FakeSource()..manual = true;
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);

        final refreshing = paged.refresh(); // call 0, hanging
        expect(paged.listState.value.isLoading, true);

        // scrolled to the bottom while refreshing: this load must not be swallowed
        final loadingMore = paged.loadMore();
        expect(
          src.calls.length,
          1,
          reason: 'no page request before the refresh settles',
        );

        src.completeCall(0); // the refresh lands: page 1 is in
        await refreshing;
        await pumpEventQueue(); // the queued load is sent in this microtask turn
        expect(src.calls.length, 2);
        src.completeCall(1); // release it
        await loadingMore;

        expect(src.calls, [
          null,
          1,
        ], reason: 'the page request uses the cursor from the refresh');
        expect(paged.listState.value.value, ['p1-a', 'p1-b', 'p2-a', 'p2-b']);
        paged.dispose();
      },
    );

    test(
      'refresh fails: the queued load is dropped instead of appending to stale data',
      () async {
        final src =
            _FakeSource()
              ..manual = true
              ..errorOnce = StateError('boom');
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);

        src.manual = false; // let the refresh fail right away
        await paged.refresh();
        expect(paged.listState.value.isFailure, true);

        await paged.loadMore();
        expect(src.calls, [
          null,
        ], reason: 'no page request after the first load failed');
        paged.dispose();
      },
    );

    test(
      'disposed while waiting: the await returns and the disposed notifiers are untouched',
      () async {
        final src = _FakeSource()..manual = true;
        final paged = UiPagedController<String, int>(fetchPage: src.fetch);
        final refreshing = paged.refresh();
        final loadingMore = paged.loadMore(); // queued behind the refresh
        paged.dispose();
        src.completeCall(0);
        await refreshing;
        await loadingMore; // passes if it neither hangs nor throws 'used after being disposed'
      },
    );
  });

  test(
    'dispose: a request in flight does not touch the disposed notifiers',
    () async {
      final src = _FakeSource()..manual = true;
      final paged = UiPagedController<String, int>(fetchPage: src.fetch);
      final pending = paged.refresh();
      paged.dispose();
      src.completeCall(0);
      await pending; // passes if it doesn't throw 'used after being disposed'
    },
  );
}
