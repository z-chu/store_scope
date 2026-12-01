# listenable_kit

[![pub package](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit)

Tools for Flutter's `ValueNotifier` / `ValueListenable`: derived values,
multi-source builders, a listenable `List` — and, if you want it, **visibility
gating** that stops widgets listening while their page is off screen.

A `ValueNotifier` holds one value and calls one callback. That is enough until a
value is derived from other values, or a widget depends on several at once;
after that the wiring has to be written by hand and cached by hand. This package
is that wiring:

- **Derived values** — `ComputedNotifier` (and `ComputedNotifier2` … `10`)
  derives a value from one or more listenables, lazily: it recomputes only
  while something listens, so a hidden page costs nothing.
- **Multi-source builders** — `.build` on a notifier, `(a, b).build` on a record
  of them, `ValueListenableBuilder2` … `10` when you prefer a widget.
- **A listenable `List`** — `ListNotifier` is a real `List` that notifies once
  per change and does not copy itself to mutate.
- **No dependencies besides Flutter** — everything takes and returns a plain
  `ValueListenable`, so it drops into any app and any container.

Visibility gating is the optional half: widgets stop listening while their page
is off screen, the way LiveData only delivers to active observers. "Covered by
another page" comes from Flutter's own `TickerMode`, so there is no route
observer to register, and it works with `IndexedStack`, `TabBarView`,
`PageView` or your own container. Most apps never need it;
[it is documented further down](#visibility).

It is part of the [store_scope](https://github.com/z-chu/store_scope) family,
but doesn't depend on it.

> 中文文档：[README.zh-CN.md](README.zh-CN.md)

```yaml
dependencies:
  listenable_kit: ^0.1.0
```

Requires Flutter 3.41 or later.

## At a glance

```dart
// A view model exposes plain ValueListenables.
class PortfolioViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});

  // Lazy: computed only while something listens, and recomputed when either
  // source changes.
  late final rows = ComputedNotifier2(
    source1: positions,
    source2: prices,
    compute: buildRows,
  );
}

// Listen with .build: no addListener / removeListener to pair up by hand.
vm.rows.build((rows) => RowList(rows))
```

`rows` is a `ValueListenable<List<Row>>` like any other, so it feeds
`build`, `ValueListenableBuilder`, or another `ComputedNotifier` down the
chain. `buildRows` runs when `positions` or `prices` change and something is
listening to `rows`; when nobody listens, nothing computes and nothing is
cached stale.

## Builders

### `ValueListenableBuilder2` … `ValueListenableBuilder10`

Like Flutter's `ValueListenableBuilder`, for 2 to 10 listenables:

```dart
ValueListenableBuilder2<User, Settings>(
  source1: vm.user,
  source2: vm.settings,
  builder: (context, user, settings, child) => ProfileHeader(user, settings),
)
```

**Shorthand:** put the listenables in a record and call `.build`. The callback
gets just the values:

```dart
(vm.user, vm.settings).build((user, settings) => ProfileHeader(user, settings))
```

For a single listenable:

```dart
vm.counter.build((count) => Text('$count'))
vm.counter((count) => Text('$count')) // same thing
```

### Gating: what it is and isn't

Every builder above follows the nearest `VisibilityScope`:

- **While hidden** it stops listening to its sources and doesn't rebuild. The
  screen keeps showing the last values.
- **On becoming visible** it rebuilds once, with the sources' current values.
  It doesn't replay what happened in between. It rebuilds even if nothing
  changed, since it wasn't listening and can't know.

Gating only holds back what flows *downstream*. It never pauses the source: a
timer, a WebSocket or a polling loop keeps running. What stops is work that
exists only because someone listens — such as a `ComputedNotifier` chain. See
[View models and visibility](#view-models-and-visibility).

Pass `visible:` to use another gate, or `VisibilityScope.alwaysVisible` to
turn gating off for one builder:

```dart
vm.unreadCount.build(
  (n) => Badge(count: n),
  visible: VisibilityScope.alwaysVisible,
)
```

Flutter's own `ValueListenableBuilder` is untouched and never gated.

### `GatedStreamBuilder`

A `StreamBuilder` with the same gating, with one difference: it **stays
subscribed** while hidden. It keeps receiving values but doesn't rebuild, and
on becoming visible rebuilds once if a value arrived. Cancelling a stream
subscription can travel all the way up (to a WebSocket subscription, say) and
lose data, so it holds back the rebuilds only.

```dart
GatedStreamBuilder<Quote>(
  stream: quotes,
  initialData: Quote.empty,
  builder: (context, quote) => QuoteRow(quote),
)
```

### `GatedNotifier`

The same gating for code that doesn't go through a builder:

```dart
final shown = vm.rows.gatedBy(VisibilityScope.of(context));
```

While the gate is closed it stops listening to the source and keeps its last
value; when it opens it notifies once with the source's current value.

## Computed values

`ComputedNotifier` derives a value from one listenable;
`ComputedNotifier2` … `ComputedNotifier10` from several:

```dart
final total = ComputedNotifier2<double, List<Item>, double>(
  source1: cart,
  source2: taxRate,
  compute: (items, rate) => subtotal(items) * (1 + rate),
);
```

**Shorthand:** `.computed` on a listenable, or on a record of listenables:

```dart
final doubled = counter.computed((n) => n * 2);
final total = (cart, taxRate).computed((items, rate) => subtotal(items) * (1 + rate));
```

- **Lazy.** It listens to its sources only while it has listeners itself.
  With none, reading `value` computes from the sources' current values.
- **De-duplicated.** It notifies only when the result changes (`!=`). If
  `compute` builds a new collection every time, pass
  `updateShouldNotify: (a, b) => !listEquals(a, b)`.
- **Treat source values as immutable.** Replace them; don't change them in
  place. Without listeners it compares a source's value with the one it last
  used; an object changed in place still equals itself, so the stale result
  is returned. A `ListNotifier` is therefore not a good source.
- Changing two sources one after another notifies twice, the first time with
  "new source 1 × old source 2". The UI doesn't notice (both land in the same
  frame), but don't hang side effects such as requests directly on a
  multi-source computed value.

## `ListNotifier`

A `List` that is also a `ValueListenable`. Change it in place — `add`, `sort`,
`removeWhere` — and every change, even a bulk one, notifies once:

```dart
final rows = ListNotifier<Row>();
rows.update((list) {
  list[3] = updated;
  list.sort(byPrice);
}); // one notification
```

Use it for large lists with frequent small changes, where copying the whole
list on every change would be wasteful. When you need old-vs-new comparisons,
computed values or to hand the list to async code, use an immutable
`ValueNotifier<List<T>>` instead. The class docs explain the trade-offs.

## `.listen`

```dart
final subscription = vm.selected.listen((item) => analytics.log(item));
// later
subscription.cancel(); // safe to call twice
```

The callback gets the new value and isn't called with the current one when
subscribing. Note that it is not gated, see below.

## Visibility

Sometimes a page stays in the tree while nobody can see it: another tab in an
`IndexedStack`, a page pushed on top, the app in the background. By default a
builder there keeps listening, keeps rebuilding, and keeps the
`ComputedNotifier`s upstream computing. Visibility gating stops that — a widget
built inside a `VisibilityScope` stops listening while its page is off screen.

```dart
// Each tab says when it is showing.
IndexedStack(
  index: tab.value,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tab, child: PortfolioPage()),
    VisibilityScope.indexed(index: 1, currentIndex: tab, child: MarketsPage()),
  ],
)

// Pages listen with .build — gated by the nearest VisibilityScope.
vm.rows.build((rows) => RowList(rows))
```

While the portfolio tab is hidden — another tab is selected, a page is pushed
on top, or the app is in the background — the builder stops listening to
`rows`. Nobody listens to `rows` any more, so it stops listening to
`positions` and `prices`, and `buildRows` isn't called at all. When the tab
shows again, the builder rebuilds once with the current values.

### `VisibilityScope`

Wrap each child of a container that keeps several pages built but shows one at
a time. Everything inside reads it through `VisibilityScope.of(context)`;
the builders in this package do that for you.

A subtree is **visible** when all of these hold:

- every enclosing `VisibilityScope` is visible (scopes nest);
- it is selected — you tell the scope, since only you know your container;
- no opaque route covers it;
- the app is in the foreground (see [`AppForeground`](#appforeground)).

**IndexedStack / bottom navigation**

```dart
final tab = ValueNotifier(0); // created once, e.g. in a State

IndexedStack(
  index: tab.value,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tab, child: const HomePage()),
    VisibilityScope.indexed(index: 1, currentIndex: tab, child: const SearchPage()),
  ],
)
```

**TabBarView**

```dart
// In a State with a TabController:
final tabIndex = ValueNotifier(0);

@override
void initState() {
  super.initState();
  controller.addListener(() => tabIndex.value = controller.index);
}

TabBarView(
  controller: controller,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tabIndex, child: const NewsTab()),
    VisibilityScope.indexed(index: 1, currentIndex: tabIndex, child: const VideoTab()),
  ],
)
```

**PageView**

```dart
final page = ValueNotifier(0);

PageView(
  onPageChanged: (i) => page.value = i,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: page, child: const IntroPage()),
    VisibilityScope.indexed(index: 1, currentIndex: page, child: const DetailsPage()),
  ],
)
```

For anything that isn't index-based, pass a `ValueListenable<bool>`:
`VisibilityScope(selected: isExpanded, child: …)`. Either way, the listenable
must be the same instance for the life of the scope — don't create it in
`build`.

**Why there's nothing to register.** When a route is fully covered by an
opaque route, Flutter's `Overlay` turns `TickerMode` off for it — that's how
animations stop on pages you can't see. `VisibilityScope` reads that, so it
works with nested navigators and any router, with no `NavigatorObserver`.
Dialogs and bottom sheets aren't opaque, so the page behind them stays
visible. A pushed page counts as covering once its transition has finished;
popping it shows the page below again from the first frame.

A side effect: anything else that turns `TickerMode` off hides the subtree
too — an unselected tab of `CupertinoTabScaffold`, or
`Visibility(visible: false, maintainState: true)`. To treat such a subtree as
visible anyway, pass `visible:` to the builders inside it.

Outside any scope, `VisibilityScope.of` returns
`VisibilityScope.alwaysVisible`, so builders work like plain ones.

### `AppForeground`

`AppForeground.instance` is a `ValueListenable<bool>` that is true while the
app is in the foreground. Use it anywhere — no `BuildContext` needed. The app
leaves the foreground only when it is sent away or about to exit
(`paused` / `detached`); brief interruptions such as an incoming call or a
system dialog (`inactive` / `hidden`) don't count, so long-lived connections
aren't torn down and rebuilt over and over.

Every `VisibilityScope` includes it. Pass `useAppForeground: false` to a scope
to ignore it.

## View models and visibility

A view model should expose plain `ValueListenable`s and not know whether its
page is showing. The gate lives where the values are listened to.

### Derived values: make them `ComputedNotifier`s

Write every derived value as a `ComputedNotifier` and listen to it with the
gated builders. When the page is hidden the builders let go, the computed
values lose their last listener, and the whole chain stops — no code needed.

Listening inside the view model with `.listen()` or `addListener` keeps the
chain alive whether or not anyone sees the result.

**Before** — the page reports its visibility, the view model wires it all up
by hand:

```dart
class HoldingsViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});
  final rows = ValueNotifier<List<Row>>([]);
  bool _visible = true;

  HoldingsViewModel() {
    positions.addListener(_rebuildRows);
    prices.addListener(_rebuildRows);
  }

  void setPageVisible(bool visible) {
    _visible = visible;
    if (visible) _rebuildRows();
  }

  void _rebuildRows() {
    if (!_visible) return;
    rows.value = buildRows(positions.value, prices.value);
  }
}
```

**After** — one line, and the page just listens:

```dart
class HoldingsViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});
  late final rows = ComputedNotifier2(
    source1: positions,
    source2: prices,
    compute: buildRows,
  );
}

// In the page:
vm.rows.build((rows) => RowList(rows))
```

### Sources: polling and sockets

Gating never stops the source. Decide that separately:

1. **Prefer following the app**, not the page. Stop polling and close sockets
   in the background with `AppForeground.instance`:

   ```dart
   AppForeground.instance.listen((foreground) {
     foreground ? socket.connect() : socket.disconnect();
   });
   ```

2. **Before stopping a source when a page hides, check who else uses its
   data.** A shared repository may feed other pages, or a decision that must
   stay current.

3. **To stop it with the page anyway,** have the page hand its visibility to
   the view model:

   ```dart
   class QuoteViewModel {
     Timer? _timer;
     ValueSubscription? _visibility;

     void bindVisibility(ValueListenable<bool> visible) {
       _visibility?.cancel();
       _visibility = visible.listen(_poll);
       _poll(visible.value);
     }

     void _poll(bool visible) {
       _timer?.cancel();
       _timer = visible ? Timer.periodic(const Duration(seconds: 5), (_) => refresh()) : null;
     }

     void dispose() {
       _visibility?.cancel();
       _timer?.cancel();
     }
   }

   // In the page's State:
   @override
   void didChangeDependencies() {
     super.didChangeDependencies();
     vm.bindVisibility(VisibilityScope.of(context));
   }
   ```

## Already using the `lifecycle` package?

[lifecycle](https://pub.dev/packages/lifecycle)'s `LifecycleController` is a
`ValueListenable<LifecycleSnapshot>`, so turning it into a gate is one line:

```dart
final visible = LifecycleScope.of(context).computed((s) => s.visible);

// As a scope for everything below:
VisibilityScope(selected: visible, child: …)

// Or for one builder:
vm.rows.build((rows) => RowList(rows), visible: visible)
```

Create `visible` once (in a `State`), not in `build`.

## License

[MIT](LICENSE)
