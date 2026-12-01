[![pub.dev Version (including pre-releases)](https://img.shields.io/pub/v/store_scope?include_prereleases)](https://pub.dev/packages/store_scope)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![zread](https://img.shields.io/badge/Ask_Zread-_.svg?style=flat&color=00b0aa&labelColor=000000&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB3aWR0aD0iMTYiIGhlaWdodD0iMTYiIHZpZXdCb3g9IjAgMCAxNiAxNiIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHBhdGggZD0iTTQuOTYxNTYgMS42MDAxSDIuMjQxNTZDMS44ODgxIDEuNjAwMSAxLjYwMTU2IDEuODg2NjQgMS42MDE1NiAyLjI0MDFWNC45NjAxQzEuNjAxNTYgNS4zMTM1NiAxLjg4ODEgNS42MDAxIDIuMjQxNTYgNS42MDAxSDQuOTYxNTZDNS4zMTUwMiA1LjYwMDEgNS42MDE1NiA1LjMxMzU2IDUuNjAxNTYgNC45NjAxVjIuMjQwMUM1LjYwMTU2IDEuODg2NjQgNS4zMTUwMiAxLjYwMDEgNC45NjE1NiAxLjYwMDFaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00Ljk2MTU2IDEwLjM5OTlIMi4yNDE1NkMxLjg4ODEgMTAuMzk5OSAxLjYwMTU2IDEwLjY4NjQgMS42MDE1NiAxMS4wMzk5VjEzLjc1OTlDMS42MDE1NiAxNC4xMTM0IDEuODg4MSAxNC4zOTk5IDIuMjQxNTYgMTQuMzk5OUg0Ljk2MTU2QzUuMzE1MDIgMTQuMzk5OSA1LjYwMTU2IDE0LjExMzQgNS42MDE1NiAxMy43NTk5VjExLjAzOTlDNS42MDE1NiAxMC42ODY0IDUuMzE1MDIgMTAuMzk5OSA0Ljk2MTU2IDEwLjM5OTlaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik0xMy43NTg0IDEuNjAwMUgxMS4wMzg0QzEwLjY4NSAxLjYwMDEgMTAuMzk4NCAxLjg4NjY0IDEwLjM5ODQgMi4yNDAxVjQuOTYwMUMxMC4zOTg0IDUuMzEzNTYgMTAuNjg1IDUuNjAwMSAxMS4wMzg0IDUuNjAwMUgxMy43NTg0QzE0LjExMTkgNS42MDAxIDE0LjM5ODQgNS4zMTM1NiAxNC4zOTg0IDQuOTYwMVYyLjI0MDFDMTQuMzk4NCAxLjg4NjY0IDE0LjExMTkgMS42MDAxIDEzLjc1ODQgMS42MDAxWiIgZmlsbD0iI2ZmZiIvPgo8cGF0aCBkPSJNNCAxMkwxMiA0TDQgMTJaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00IDEyTDEyIDQiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSIxLjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPgo8L3N2Zz4K&logoColor=ffffff)](https://zread.ai/z-chu/store_scope)

# store_scope

> 中文版：[README.zh-CN.md](README.zh-CN.md)

## Overview

**store_scope** is a Jetpack-style ViewModel for Flutter: a **dependency injection
container scoped to the widget tree**. A view model is created with its page
and disposed with it, with no code generation and no global singletons. It
handles the part of state management that is genuinely hard, **scoped
lifetime and dependency injection**, and deliberately brings no reactivity of
its own: state lives in Flutter's own `ValueNotifier`.

Two companion packages in this repository fill the gaps `ValueNotifier` leaves
in a real app. **listenable_kit** adds computed values, multi-source builders,
and builders that stop listening while their page is off screen (like
LiveData). **ui_state_kit** describes a network request as loading, success or
failure in one type, and handles races between requests. The packages don't
depend on each other; you can use any one of them alone.

## Mental model

If you have shipped an Android or iOS app, you know the pattern already: a
**view model** bound to a screen, created with `init()` when the screen opens
and cleaned up when it closes. store_scope brings that pattern to Flutter as it
is, with four concepts:

- A **ViewModel** is a plain Dart class. The state a page needs lives in its
  fields, and it has a well-defined `init()` and `dispose()`.
- A **provider** is the recipe for an instance. How long the instance lives
  (as long as a page, or as long as the app) is decided where the provider is
  defined.
- A **StoreScope** wraps the app. It holds a **Store**, where every created
  instance is kept.
- A page gets its view model with **`space.bind(provider)`**. When the last
  page that bound it goes away, the view model is disposed; there is no
  `dispose()` to write in your `State`.

![A page gets its ViewModel with space.bind; the ViewModel's fields are a ValueNotifier, a UiStateNotifier and a ComputedNotifier; the ViewModel gets the API with space.share; when a value changes the page rebuilds](docs/images/architecture.en.svg)

Which type a field has depends on where its data comes from: plain state is a
Flutter `ValueNotifier`; the result of a network request is ui_state_kit's
`UiStateNotifier`; a value computed from other fields is listenable_kit's
`ComputedNotifier`. All of them are `ValueListenable`s, so the page listens to
each of them the same way.

## The packages

| Package | Purpose | |
|---|---|---|
| [store_scope](packages/store_scope) | lifetime and dependency injection for view models | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [listenable_kit](packages/listenable_kit) | computed values, multi-source builders, pausing while off screen | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [ui_state_kit](packages/ui_state_kit) | state of async requests, and their races | [![pub](https://img.shields.io/pub/v/ui_state_kit.svg)](https://pub.dev/packages/ui_state_kit) |

```yaml
dependencies:
  store_scope: ^0.4.3
  listenable_kit: ^0.1.1
  ui_state_kit: ^0.1.0
```

## Getting started

The steps below walk through a small shop app to show how the three packages
fit together.

### 1. A view model per page

Wrap the app in a `StoreScope`:

```dart
void main() => runApp(const StoreScope(child: ShopApp()));
```

A view model is a plain class that keeps its state in `ValueNotifier`s. A
provider describes how to create it:

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);

  @override
  void init() {
    super.init();
    // Setup goes here: read the arguments, start the first request.
  }

  void increment() => count.value++;

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }
}

final counterProvider = ViewModelProvider((space) => CounterVm());
```

A page gets it with `space.bind` and shows the number with Flutter's own
`ValueListenableBuilder`:

```dart
class CounterPage extends StatelessWidget with ScopedStatelessMixin {
  const CounterPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(counterProvider);
    return ValueListenableBuilder<int>(
      valueListenable: vm.count,
      builder: (context, count, child) {
        return TextButton(onPressed: vm.increment, child: Text('$count'));
      },
    );
  }
}
```

The first `bind` creates the view model and calls `init()`. When the page
leaves the widget tree, the view model's `dispose()` runs — that is where it
releases what it holds. Pages that bind the same provider share one instance,
which is disposed when the last of them leaves.

![When the page opens, CounterVm is created and init() runs; while in use the page reads and writes it; when the page closes, dispose() runs](docs/images/lifecycle.en.svg)

### 2. Loading data

A network request is always in one of four states: not started
(`UiInitial`), loading (`UiLoading`), succeeded (`UiSuccess`) or failed
(`UiFailure`). ui_state_kit defines them as one type, `UiState`, which you can put
in a plain `ValueNotifier`. When you send a request, set the states by hand,
in order: loading first, then success if the request returns, or failure if
it throws:

```dart
class ProductsVm extends ViewModel {
  ProductsVm(this._api);
  final ShopApi _api;

  final products = ValueNotifier<UiState<List<Product>>>(const UiInitial());

  @override
  void init() {
    super.init();
    refresh(); // start the first request
  }

  Future<void> refresh() async {
    products.value = const UiLoading(); // loading
    try {
      final list = await _api.fetchProducts();
      products.value = UiSuccess(list); // succeeded: store the data
    } catch (error) {
      products.value = UiFailure(error, retry: refresh); // failed: store the error and how to retry
    }
  }

  @override
  void dispose() {
    products.dispose();
    super.dispose();
  }
}

final shopApiProvider = Provider.shared((space) => ShopApi());
final productsProvider = ViewModelProvider(
  (space) => ProductsVm(space.share(shopApiProvider)),
);
```

![UiInitial goes to UiLoading when a request starts, then to UiSuccess when it succeeds or UiFailure when it throws; retrying or refreshing goes back to UiLoading](docs/images/ui-state.en.svg)

The page shows something different for each state:

```dart
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.products,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is UiFailure<List<Product>>) {
      return TextButton(onPressed: state.retry, child: const Text('Retry'));
    }
    if (state.isSuccess) {
      return ProductList(state.value!);
    }
    return const SizedBox(); // not loaded yet
  },
)
```

This version has one gap: if the user refreshes twice and the first request
comes back after the second, it overwrites the newer data. ui_state_kit's
`UiStateNotifier` has a `run` method that does the steps above and closes that
gap; see the [ui_state_kit docs](packages/ui_state_kit/README.md).

### 3. Derived values

Add a search box. The list to show depends on two things: the products and
the query. `ComputedNotifier2` combines them and recomputes whenever either
changes:

```dart
// In ProductsVm
final query = ValueNotifier('');

late final visibleProducts = ComputedNotifier2(
  source1: products,
  source2: query,
  compute: (UiState<List<Product>> state, String q) {
    if (!state.isSuccess) {
      return state; // loading or failed: pass it through
    }
    final filtered = state.value!.where((p) => p.name.contains(q)).toList();
    return UiSuccess(filtered);
  },
);
```

The page now listens to `visibleProducts`, and the search box sets `query`:

```dart
TextField(onChanged: (q) => vm.query.value = q)

ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // same as in the previous section
  },
)
```

`visibleProducts` is lazy: while nobody listens to it, it doesn't listen to
`products` and `query` either.

### 4. Stop listening when the page is hidden

Bottom navigation is usually an `IndexedStack`. It keeps every tab in the
widget tree, so hidden tabs keep listening to their data and keep rebuilding.

First, in the page that holds the bottom navigation, wrap each tab in a
`VisibilityScope`:

```dart
class _HomePageState extends State<HomePage> {
  // The selected tab. VisibilityScope listens to it, so it is a
  // ValueNotifier rather than an int.
  final tab = ValueNotifier(0);

  @override
  void dispose() {
    tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: tab.value,
        children: [
          VisibilityScope.indexed(index: 0, currentIndex: tab, child: const ProductsPage()),
          VisibilityScope.indexed(index: 1, currentIndex: tab, child: const OrdersPage()),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: tab.value,
        onTap: (index) {
          setState(() {
            tab.value = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.store), label: 'Products'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt), label: 'Orders'),
        ],
      ),
    );
  }
}
```

`VisibilityScope.indexed(index: 0, currentIndex: tab, ...)` means: this tab is
on screen while `tab.value` is 0.

Then, in `ProductsPage`, replace the `ValueListenableBuilder` from the previous
section with listenable_kit's `GatedValueListenableBuilder`. The parameters
are the same; only the class name changes:

```dart
// Before
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // return a widget for each state
  },
)

// After
GatedValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // return a widget for each state: the same code as before
  },
)
```

You don't pass `GatedValueListenableBuilder` anything about visibility. It
walks up the widget tree to the nearest `VisibilityScope`, the one wrapping
`ProductsPage`, and then:

- When you switch to Orders, `ProductsPage` stays in the `IndexedStack`, but
  `GatedValueListenableBuilder` stops listening to `visibleProducts`. With no
  listeners left, `visibleProducts` stops computing.
- When you switch back to Products, it listens again and rebuilds once with
  the current value.

Flutter's own `ValueListenableBuilder` would keep listening and rebuilding
after you switch away.

![While Tab 1 is on screen its builders listen and rebuild on change; after switching to Tab 2, Tab 1 stays in the IndexedStack but is paused, neither listening nor computing; back on Tab 1 it rebuilds once with the latest data](docs/images/tabs.en.svg)

`GatedValueListenableBuilder` also stops listening when a full-screen route is pushed on top of the
page, or when the app goes to the background. Dialogs and bottom sheets don't
fully cover the page, so they don't count. None of this needs extra code:
"covered" is read from Flutter's own `TickerMode`, so there is no
`NavigatorObserver` to register.

### 5. Sharing between pages

The cart has to survive navigation, so define it with `.shared`; it lives as
long as the `StoreScope`:

```dart
class CartVm extends ViewModel {
  final items = ListNotifier<Product>();

  void add(Product p) => items.add(p);

  @override
  void dispose() {
    items.dispose();
    super.dispose();
  }
}

final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

```dart
final cart = context.share(cartProvider);

ValueListenableBuilder<List<Product>>(
  valueListenable: cart.items,
  builder: (context, items, child) {
    return Badge(
      label: Text('${items.length}'),
      child: const Icon(Icons.shopping_cart),
    );
  },
)
```

A detail page needs one view model per product id. Give the provider an
argument:

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

If your project already manages global services with get_it, you can keep it
for those and use store_scope only for the pages' view models, writing
`ProductsVm(getIt<ShopApi>())` in the provider. See
[Comparison with alternatives](docs/comparison.md#using-it-together-with-store_scope)
for how to split the work.

| Lifetime | Define with | Get with |
|---|---|---|
| A page | `ViewModelProvider(...)` | `space.bind(p)` |
| The app | `ViewModelProvider.shared(...)` | `context.share(p)` |
| One per argument | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

### 6. Testing

Replace the API with a fake through `overrides`; the view models stay real:

```dart
await tester.pumpWidget(
  StoreScope(
    overrides: [shopApiProvider.overrideWithValue(FakeShopApi())],
    child: const ShopApp(),
  ),
);
```

## Compared with GetX and Riverpod

The same tasks in each. For a fuller comparison, including provider and
get_it, see [Comparison with alternatives](docs/comparison.md).

| | GetX | Riverpod | Here |
|---|---|---|---|
| Hold a value | `0.obs` | a `Notifier` and a provider | `ValueNotifier(0)` |
| Show it | `Obx(() => …)` | `ref.watch(…)` in a `ConsumerWidget` | `ValueListenableBuilder` |
| Derive a value | workers, or a getter inside `Obx` | another provider | `ComputedNotifier` |
| Dispose with the page | `Get.put` / Bindings | `autoDispose` | `space.bind(…)` |
| Get a dependency | `Get.find()` | `ref.read(…)` | `space.share(…)` |
| Loading and errors | `StateMixin` / `RxStatus` | `AsyncValue` | `UiState` |

The main difference is the state itself: here it is Flutter's own
`ValueNotifier`, and store_scope only creates and disposes things. If a
project already uses bloc or signals, those can live inside a view model with
store_scope managing their lifetime; see the
[store_scope docs](packages/store_scope/README.md#with-other-reactive-libraries).

## More

- Interactive docs and Q&A: <https://zread.ai/z-chu/store_scope>
- [Comparison with alternatives](docs/comparison.md): Riverpod, provider,
  get_it and GetX side by side, and how to choose.
- [store_scope](packages/store_scope/README.md): scopes, lifetimes, providers
  with arguments, cascading disposal, test overrides.
- [listenable_kit](packages/listenable_kit/README.md): visibility in
  `TabBarView` and `PageView`, multi-source builders, polling in view models.
- [ui_state_kit](packages/ui_state_kit/README.md): the rules for `run`, `push`,
  `cancel` and `reset`; pagination.
- Each package has a runnable app in its `example/` folder.

Contributing: [CONTRIBUTING.md](CONTRIBUTING.md). License: [MIT](LICENSE).
