# store_scope

This repository holds three Flutter packages for managing state with Flutter's
own `ValueNotifier`:

- [store_scope](packages/store_scope): lifetime and dependency injection for
  view models. A view model is created when a page opens and disposed when it
  closes.
- [listenable_kit](packages/listenable_kit): helpers for `ValueNotifier`, such
  as computed values and multi-source builders. Its builders stop listening
  while their page is off screen.
- [ui_state](packages/ui_state): a sealed type for the state of an async
  request (loading, success, failure), and a notifier that runs requests and
  handles races.

The packages don't depend on each other; you can use any one of them alone.

> 中文版：[README.zh-CN.md](README.zh-CN.md)

```yaml
dependencies:
  store_scope: ^0.4.1
  listenable_kit: ^0.1.0
  ui_state: ^0.1.0
```

The sections below walk through a small shop app to show how they fit
together.

## 1. A view model per page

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
    addCloseable(count.dispose);
  }

  void increment() => count.value++;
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
leaves the widget tree, the view model's `dispose()` runs, along with
everything registered through `addCloseable`. Pages that bind the same
provider share one instance, which is disposed when the last of them leaves.

```mermaid
sequenceDiagram
    participant Page as CounterPage
    participant Store as store_scope
    participant VM as CounterVm
    Page->>Store: space.bind(counterProvider)
    Store->>VM: create, call init()
    Note over Page,VM: the page uses vm.count
    Page->>Store: page leaves the widget tree
    Store->>VM: call dispose() and the addCloseable callbacks
```

## 2. Loading data

`UiStateNotifier` holds the state of a request: not started (`UiInitial`),
loading (`UiLoading`), succeeded (`UiSuccess`) or failed (`UiFailure`). Call
`run` with the function that loads the data. It sets the state to loading,
calls the function, then sets success or failure depending on the result:

```dart
class ProductsVm extends ViewModel {
  ProductsVm(this._api);
  final ShopApi _api;

  final products = UiStateNotifier<List<Product>>();

  @override
  void init() {
    super.init();
    addCloseable(products.dispose);
    refresh();
  }

  void refresh() {
    products.run(() => _api.fetchProducts());
  }
}

final shopApiProvider = Provider.shared((space) => ShopApi());
final productsProvider = ViewModelProvider(
  (space) => ProductsVm(space.share(shopApiProvider)),
);
```

The page shows something different for each state:

```dart
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.products,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.isFailure) {
      return TextButton(onPressed: vm.refresh, child: const Text('Retry'));
    }
    if (state.isSuccess) {
      return ProductList(state.value!);
    }
    return const SizedBox(); // not loaded yet
  },
)
```

If `refresh` is called twice in a row, the later call wins: the earlier
request's result is discarded even if it arrives last, so it can't overwrite
newer data.

## 3. Derived values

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

## 4. Stop listening when the page is hidden

Bottom navigation is usually an `IndexedStack`, which keeps every tab in the
widget tree, so hidden tabs keep rebuilding. Mark each tab with a
`VisibilityScope`:

```dart
final tab = ValueNotifier(0); // the selected tab, kept in a State

IndexedStack(
  index: tab.value,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tab, child: const ProductsPage()),
    VisibilityScope.indexed(index: 1, currentIndex: tab, child: const OrdersPage()),
  ],
)
```

Then, inside the tab, replace `ValueListenableBuilder` with listenable_kit's
`.build`. The code inside the builder stays the same:

```dart
vm.visibleProducts.build((state) {
  // same code as in the builder above
})
```

The difference from `ValueListenableBuilder`: when the products tab is
switched away, `.build` stops listening to `visibleProducts`, which then has
no listeners and stops computing. When the tab comes back, `.build` rebuilds
once with the current value.

```mermaid
sequenceDiagram
    participant Data as products / query
    participant Derived as visibleProducts
    participant UI as .build on the page
    Data->>Derived: data changes
    Derived->>UI: rebuild
    Note over UI: switched to another tab, stops listening
    Data->>Data: data keeps changing, visibleProducts isn't computed
    Note over UI: switched back
    UI->>Derived: read current value, rebuild once
```

The same happens when a route is pushed on top of the page or the app goes
to the background. Route coverage is read from Flutter's `TickerMode`, so
there is no `NavigatorObserver` to register.

## 5. Sharing between pages

The cart has to survive navigation, so define it with `.shared`; it lives as
long as the `StoreScope`:

```dart
class CartVm extends ViewModel {
  final items = ListNotifier<Product>();
  void add(Product p) => items.add(p);
}

final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

```dart
final cart = context.share(cartProvider);
cart.items.build((items) => Badge(
  label: Text('${items.length}'),
  child: const Icon(Icons.shopping_cart),
))
```

A detail page needs one view model per product id. Give the provider an
argument:

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

| Lifetime | Define with | Get with |
|---|---|---|
| A page | `ViewModelProvider(...)` | `space.bind(p)` |
| The app | `ViewModelProvider.shared(...)` | `context.share(p)` |
| One per argument | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

## 6. Testing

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

The same tasks in each:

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
[store_scope docs](packages/store_scope/README.md#reactivity-is-yours).

## More

- [store_scope](packages/store_scope/README.md): scopes, lifetimes, providers
  with arguments, cascading disposal, test overrides.
- [listenable_kit](packages/listenable_kit/README.md): visibility in
  `TabBarView` and `PageView`, multi-source builders, polling in view models.
- [ui_state](packages/ui_state/README.md): the rules for `run`, `push`,
  `cancel` and `reset`; pagination.
- Each package has a runnable app in its `example/` folder.

Contributing: [CONTRIBUTING.md](CONTRIBUTING.md). License: [MIT](LICENSE).
