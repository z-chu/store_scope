# store_scope

**State management for Flutter with the tools you already have.**
A `ViewModel` that lives and dies with its page, plain `ValueNotifier`s for
state — and nothing new to learn in between.

> 📖 中文版见 [README.zh-CN.md](README.zh-CN.md)

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);
  void increment() => count.value++;
}

final counterProvider = ViewModelProvider((space) => CounterVm());

class CounterPage extends StatelessWidget with ScopedStatelessMixin {
  const CounterPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(counterProvider); // created when the page opens,
    return vm.count.build(                  // disposed when it closes
      (count) => TextButton(onPressed: vm.increment, child: Text('$count')),
    );
  }
}
```

That's the whole idea. No `Get.put`, no `ref.watch`, no `.obs`, no code
generation. If you know `ValueNotifier`, you already know most of it.

---

## Three small packages

Each one works alone; together they cover what Android developers know as
ViewModel + LiveData.

| Package | Gives you | |
|---|---|---|
| [**store_scope**](packages/store_scope) | `ViewModel`s that are created with a page and disposed with it — plus dependency injection for whatever they need. | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [**listenable_kit**](packages/listenable_kit) | `.build`, `.computed` and friends for `ValueNotifier` — and widgets that stop listening while their page is off screen. | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [**ui_state**](packages/ui_state) | Loading / success / failure as one sealed type, and a notifier that runs requests without races. | [![pub](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state) |

```mermaid
flowchart LR
    Page["📱 Page<br/>vm.field.build(...)"]
    VM["🧠 ViewModel<br/>ValueNotifier fields"]
    Api["🌐 Repository / API"]
    Page -- "space.bind" --> VM
    VM -- "space.share" --> Api
    VM -. "notifies" .-> Page
```

The page asks for a ViewModel, the ViewModel asks for what it needs, and
values flow back to the page. That's the whole architecture.

```yaml
dependencies:
  store_scope: ^0.4.1
  listenable_kit: ^0.1.0
  ui_state: ^0.1.0
```

---

## A tour, one step at a time

We'll build a tiny shop: a product list with search, a cart badge, and a
detail page. Each step adds one idea.

### Step 1 · A ViewModel that cleans up after itself

Wrap the app once:

```dart
void main() => runApp(const StoreScope(child: ShopApp()));
```

Then write a ViewModel — a plain class — and a provider that says how to make
it:

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);

  @override
  void init() {
    super.init();
    addCloseable(count.dispose); // runs when the ViewModel is disposed
  }

  void increment() => count.value++;
}

final counterProvider = ViewModelProvider((space) => CounterVm());
```

A page binds it with `space.bind`. You never call `dispose()` yourself:

```mermaid
sequenceDiagram
    actor User
    participant Page as CounterPage
    participant Store as store_scope
    participant VM as CounterVm
    User->>Page: opens the page
    Page->>Store: space.bind(counterProvider)
    Store->>VM: create, then init()
    Note over Page,VM: the page uses vm.count ...
    User->>Page: leaves the page
    Page->>Store: page's scope ends
    Store->>VM: dispose() and every addCloseable
```

Two pages that bind the same provider share one instance; it is disposed when
the **last** of them goes away.

### Step 2 · Loading data: four states, no boilerplate

Loading something always looks the same: show a spinner, then the data or an
error with a retry button. `UiState` names those states, and
`UiStateNotifier.run` moves between them for you:

```mermaid
stateDiagram-v2
    direction LR
    [*] --> UiInitial
    UiInitial --> UiLoading: run
    UiLoading --> UiSuccess: done
    UiLoading --> UiFailure: throws
    UiFailure --> UiLoading: retry
    UiSuccess --> UiLoading: run again, old data kept
```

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

  Future<void> refresh() => products.run(_api.fetchProducts);
}

final shopApiProvider = Provider.shared((space) => ShopApi());
final productsProvider = ViewModelProvider(
  (space) => ProductsVm(space.share(shopApiProvider)),
);
```

The page is a `switch` — the compiler tells you if you forgot a state:

```dart
vm.products.build((state) => switch (state) {
  UiInitial() || UiLoading() => const Center(child: CircularProgressIndicator()),
  UiSuccess(:final value) => ProductList(value),
  UiFailure(:final retry) => TextButton(onPressed: retry, child: const Text('Retry')),
})
```

No `try`/`catch`, no `isLoading` flag. And if the user pulls to refresh twice,
a slow first response can never overwrite the second one.

### Step 3 · Derived values: search without bookkeeping

Add a search box. The visible list depends on two things — the products and
the query — so combine them with `.computed`:

```dart
// In ProductsVm:
final query = ValueNotifier('');

late final visibleProducts = (products, query).computed(
  (state, q) => state.mapValue(
    (list) => list.where((p) => p.name.contains(q)).toList(),
  ),
);
```

```dart
// On the page:
TextField(onChanged: (q) => vm.query.value = q)

vm.visibleProducts.build((state) => switch (state) { /* same as before */ })
```

When either input changes, `visibleProducts` recomputes and the list rebuilds.
Nothing to wire up, nothing to unsubscribe.

### Step 4 · Pages you can't see do no work

Put the shop in a bottom navigation bar. With an `IndexedStack`, every tab
stays alive — so normally every tab keeps rebuilding, even the hidden ones.
Tell each tab when it's showing:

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

Now every `.build` inside the products tab stops listening while it is hidden:

```mermaid
sequenceDiagram
    participant Data as products / query
    participant Derived as visibleProducts
    participant UI as .build on the page
    Note over UI: tab on screen
    Data->>Derived: changes
    Derived->>UI: rebuild
    Note over UI: user switches tab: UI stops listening
    Data->>Data: still updates, nobody filters
    Note over UI: user comes back
    UI->>Derived: read current value, rebuild once
```

The same happens when another page is pushed on top, or the app goes to the
background. You don't register a route observer: Flutter already tells hidden
routes to stop animating, and `VisibilityScope` listens to that.

### Step 5 · Sharing between pages

The cart must survive navigation, so make it live as long as the app — use
`.shared`:

```dart
class CartVm extends ViewModel {
  final items = ListNotifier<Product>();
  void add(Product p) => items.add(p);
}

final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

Any widget can reach it:

```dart
final cart = context.share(cartProvider);
cart.items.build((items) => Badge(
  label: Text('${items.length}'),
  child: const Icon(Icons.shopping_cart),
))
```

A detail page needs to know *which* product — give the provider an argument.
Each id gets its own ViewModel:

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

| How long should it live? | Write | Get it with |
|---|---|---|
| As long as a page | `ViewModelProvider(...)` | `space.bind(p)` |
| As long as the app | `ViewModelProvider.shared(...)` | `context.share(p)` |
| One per argument | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

### Step 6 · Testing: swap one piece

Replace the API with a fake; every ViewModel above runs for real:

```dart
await tester.pumpWidget(
  StoreScope(
    overrides: [shopApiProvider.overrideWithValue(FakeShopApi())],
    child: const ShopApp(),
  ),
);
```

---

## What you didn't have to learn

GetX and Riverpod are capable libraries. They also come with their own world:
their own way to hold state, to read it, to find dependencies, and (for
Riverpod, optionally) to generate code. Here, the state is Flutter's own
`ValueNotifier`:

| You want to… | GetX | Riverpod | Here |
|---|---|---|---|
| hold a value | `0.obs` | a `Notifier` + provider | `ValueNotifier(0)` |
| show it | `Obx(() => …)` | `ref.watch(…)` in a `ConsumerWidget` | `value.build(…)` |
| derive one | workers / getters inside `Obx` | another provider | `.computed(…)` |
| tie a controller to a page | `Get.put` / bindings | `autoDispose` providers | `space.bind(…)` |
| find a dependency | `Get.find()` from anywhere | `ref.read(…)` | `space.share(…)` |
| show loading / error | `StateMixin` / `RxStatus` | `AsyncValue` | `UiState` + `switch` |

What you learn is three names — `ViewModel`, a provider, `space.bind` — on top
of Flutter you already know. Everything else is plain Dart you can step through
in a debugger.

Already using bloc or signals? store_scope doesn't mind what's inside a
ViewModel: keep your reactive types and let store_scope manage their lifetime
([how](packages/store_scope/README.md#reactivity-is-yours)).

---

## Learn more

- [store_scope](packages/store_scope/README.md) — scopes, lifetimes, argument
  families, dependency cascades, overrides.
- [listenable_kit](packages/listenable_kit/README.md) — visibility in tabs,
  `TabBarView` and `PageView`, multi-source builders, view models and polling.
- [ui_state](packages/ui_state/README.md) — who wins between `run`, `push`,
  `cancel` and `reset`; pagination.
- Runnable examples live in each package's `example/` folder.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
