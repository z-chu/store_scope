[![pub.dev Version (including pre-releases)](https://img.shields.io/pub/v/store_scope?include_prereleases)](https://pub.dev/packages/store_scope)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![zread](https://img.shields.io/badge/Ask_Zread-_.svg?style=flat&color=00b0aa&labelColor=000000&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB3aWR0aD0iMTYiIGhlaWdodD0iMTYiIHZpZXdCb3g9IjAgMCAxNiAxNiIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHBhdGggZD0iTTQuOTYxNTYgMS42MDAxSDIuMjQxNTZDMS44ODgxIDEuNjAwMSAxLjYwMTU2IDEuODg2NjQgMS42MDE1NiAyLjI0MDFWNC45NjAxQzEuNjAxNTYgNS4zMTM1NiAxLjg4ODEgNS42MDAxIDIuMjQxNTYgNS42MDAxSDQuOTYxNTZDNS4zMTUwMiA1LjYwMDEgNS42MDE1NiA1LjMxMzU2IDUuNjAxNTYgNC45NjAxVjIuMjQwMUM1LjYwMTU2IDEuODg2NjQgNS4zMTUwMiAxLjYwMDEgNC45NjE1NiAxLjYwMDFaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00Ljk2MTU2IDEwLjM5OTlIMi4yNDE1NkMxLjg4ODEgMTAuMzk5OSAxLjYwMTU2IDEwLjY4NjQgMS42MDE1NiAxMS4wMzk5VjEzLjc1OTlDMS42MDE1NiAxNC4xMTM0IDEuODg4MSAxNC4zOTk5IDIuMjQxNTYgMTQuMzk5OUg0Ljk2MTU2QzUuMzE1MDIgMTQuMzk5OSA1LjYwMTU2IDE0LjExMzQgNS42MDE1NiAxMy43NTk5VjExLjAzOTlDNS42MDE1NiAxMC42ODY0IDUuMzE1MDIgMTAuMzk5OSA0Ljk2MTU2IDEwLjM5OTlaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik0xMy43NTg0IDEuNjAwMUgxMS4wMzg0QzEwLjY4NSAxLjYwMDEgMTAuMzk4NCAxLjg4NjY0IDEwLjM5ODQgMi4yNDAxVjQuOTYwMUMxMC4zOTg0IDUuMzEzNTYgMTAuNjg1IDUuNjAwMSAxMS4wMzg0IDUuNjAwMUgxMy43NTg0QzE0LjExMTkgNS42MDAxIDE0LjM5ODQgNS4zMTM1NiAxNC4zOTg0IDQuOTYwMVYyLjI0MDFDMTQuMzk4NCAxLjg4NjY0IDE0LjExMTkgMS42MDAxIDEzLjc1ODQgMS42MDAxWiIgZmlsbD0iI2ZmZiIvPgo8cGF0aCBkPSJNNCAxMkwxMiA0TDQgMTJaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00IDEyTDEyIDQiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSIxLjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPgo8L3N2Zz4K&logoColor=ffffff)](https://zread.ai/z-chu/store_scope)

# store_scope

A Jetpack-style ViewModel for Flutter. A view model is created with its page
and disposed with it; what pages need to share can live as long as the app.
No code generation and no global singletons.

store_scope does two things: it decides when objects are created and
disposed (lifetime), and how they get hold of each other (dependency
injection). How the UI updates when data changes is up to you: use Flutter's
own `ValueNotifier`, or signals, or bloc.

> 中文文档：[README.zh-CN.md](README.zh-CN.md)

Two companion packages live in the same repository. They don't depend on
store_scope; add them when you need them:

- [listenable_kit](https://pub.dev/packages/listenable_kit): computed values,
  multi-source builders, and builders that stop listening while their page is
  off screen.
- [ui_state_kit](https://pub.dev/packages/ui_state_kit): one type for the
  loading, success and failure states of a network request, plus handling of
  races between requests.

For how the three fit together, see the
[getting started guide in the repository](https://github.com/z-chu/store_scope/blob/main/README.md).

## Install

```yaml
dependencies:
  store_scope: ^0.4.3
```

## Getting started

The steps below build a counter page: the view model is created when the page
opens and disposed when it closes.

### 1. Wrap the app in a `StoreScope`

```dart
void main() => runApp(const StoreScope(child: MyApp()));
```

The `StoreScope` holds a `Store`, where every created instance is kept. Once
around the whole app is enough.

### 2. Write a view model

A view model is a plain Dart class that extends `ViewModel`. The state a page
needs lives in its fields; here it is Flutter's own `ValueNotifier`:

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);

  @override
  void init() {
    super.init();
    // Setup goes here: read the arguments, start the first request.
  }

  void increment() {
    count.value++;
  }

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }
}
```

`init()` runs once after creation and `dispose()` runs once on disposal.
store_scope calls both; you never call them yourself.

### 3. Define a provider

A provider describes how to create the view model. It is usually a top-level
`final`:

```dart
final counterProvider = ViewModelProvider((space) => CounterVm());
```

### 4. Use it in a page

Mix `ScopedStatelessMixin` into the page and write `buildScoped` instead of
`build`. You get a `StoreSpace`, and `space.bind` gives you the view model:

```dart
class CounterPage extends StatelessWidget with ScopedStatelessMixin {
  const CounterPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(counterProvider);
    return Scaffold(
      body: Center(
        child: ValueListenableBuilder<int>(
          valueListenable: vm.count,
          builder: (context, count, child) {
            return Text('$count');
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: vm.increment,
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

What happens at runtime:

1. On the first build of `CounterPage`, `space.bind(counterProvider)` creates
   a `CounterVm` and calls its `init()`.
2. Every later build calls `space.bind` again and gets the same instance.
3. When `CounterPage` leaves the widget tree, store_scope calls
   `CounterVm.dispose()`, which disposes `count`. There is no `dispose()` to
   write in a `State`.

If two pages bind the same provider, they get the same instance, and it is
disposed once both pages have left.

## Lifetime is decided where the provider is defined

How long an instance lives is written on the line that defines its provider;
the places that use it don't choose again.

```dart
// Lives with a page: disposed when the last page that bound it leaves.
final counterProvider = ViewModelProvider((space) => CounterVm());

// Lives with the app: created on first use, kept until the StoreScope is removed.
final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

App-lifetime instances are read with `share`, which needs no page scope:

```dart
final cart = context.share(cartProvider);
```

`share` only accepts providers defined with `.shared`; passing a page-lifetime
provider to it is a compile error. So an instance meant to be disposed with its
page can't accidentally be read as a global one.

Plain objects that aren't view models are defined with `Provider`. They have
no `init()` or `dispose()`; pass a `disposer` if they need cleaning up:

```dart
// Lives with a page
final databaseProvider = Provider.from(
  (space) => Database(),
  disposer: (db) => db.close(),
);

// Lives with the app
final shopApiProvider = Provider.shared((space) => ShopApi());
```

| Lives with | Define with | Get with |
|---|---|---|
| A page | `ViewModelProvider(...)` / `Provider.from(...)` | `space.bind(p)` |
| A flow spanning several pages | `ViewModelProvider(...)` / `Provider.from(...)` | `store.bindWith(p, scope)`, where `scope` is a `DisposeStateNotifier` you hold and dispose when the flow ends |
| The app | `ViewModelProvider.shared(...)` / `Provider.shared(...)` | `context.share(p)` / `space.share(p)` |

Two more things about `bind`:

- **Binding the same provider again in the same page has no effect**; no extra
  reference is counted. So it's fine to call it right in `build`.
- **You don't have to use the return value.** To keep an instance alive with
  the current page without using it yet, write `space.bind(analyticsProvider);`
  and the analyzer won't complain. Don't write `late final x = space.bind(p);`
  though: a `late` field that is never read never runs, so nothing is bound.

## Providers with arguments

When a detail page needs one view model per product id, use `withArgument`:

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id),
);

final vm = space.bind(productDetailProvider('42'));
```

Equal arguments mean the same instance: `productDetailProvider('42')` gives the
same one wherever it is bound, and `productDetailProvider('7')` is another.
Arguments are compared by value, and `List`, `Map` and `Set` by content. Up to
six arguments are supported (`withArgument` to `withArgument6`).

To make the instance for each argument live with the app, add `.asShared` to
the definition and read it with `share`:

```dart
final userProvider = Provider.withArgument(
  (space, int id) => User(id),
).asShared;

final user = context.share(userProvider(42));
```

A provider lives either with a page or with the app. That is decided once, in
the definition, and never mixed where it is used.

## A view model's `init()` and `dispose()`

A fuller example: subscribe to data and start refreshing on a timer when the
page opens, and stop all of it when the page closes.

```dart
class FeedVm extends ViewModel {
  FeedVm(this._repo);
  final FeedRepository _repo;

  final items = ValueNotifier<List<Item>>([]);
  StreamSubscription<List<Item>>? _sub;
  Timer? _timer;

  @override
  void init() {
    super.init();
    _sub = _repo.watchItems().listen((list) {
      items.value = list;
    });
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _repo.reload();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    items.dispose();
    super.dispose();
  }
}

final feedRepositoryProvider = Provider.shared((space) => FeedRepository());

final feedProvider = ViewModelProvider(
  (space) => FeedVm(space.share(feedRepositoryProvider)),
);
```

Whatever `init()` starts, `dispose()` stops, and `dispose()` ends with
`super.dispose()`.

If a resource is created only after `init()`, such as a poller restarted
halfway through, you can also hand its cleanup to the view model with
`addCloseable`, `addSubscription` or `addKeyedCloseable`; those run in the same
`dispose()`.

## Dependencies between providers

A provider's creator receives a `StoreSpace`, so it can bind other providers:

```dart
final repositoryProvider = Provider.from((space) => Repository());

final profileProvider = ViewModelProvider((space) {
  final repository = space.bind(repositoryProvider);
  return ProfileVm(repository);
});
```

The `Repository` bound here hangs off the `ProfileVm`, not off the page. When
the `ProfileVm` is disposed, the `Repository` is disposed with it (unless
something else still binds it).

Disposal runs inside-out: the `Repository` is disposed **before**
`ProfileVm.dispose()` runs. So don't use `repository` inside
`ProfileVm.dispose()`.

Dependencies that live with the app are read with `space.share`; they are not
disposed with the `ProfileVm`.

## Getting a `StoreSpace` in a widget

Pick one by the kind of widget you're writing:

```dart
// StatelessWidget: mix in ScopedStatelessMixin and write buildScoped.
class CounterPage extends StatelessWidget with ScopedStatelessMixin {
  const CounterPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  }
}

// StatefulWidget: mix ScopedStateMixin into the State and use space.
class _CounterPageState extends State<CounterPage> with ScopedStateMixin {
  @override
  Widget build(BuildContext context) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  }
}

// No new class: use ScopedBuilder.
ScopedBuilder(
  builder: (context, space, child) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  },
)
```

When you need the scope as a `Listenable`, for example to call
`context.store.bindWith(p, scope)`, use `space.scope`. `ScopedStateMixin` also
provides `scope` directly.

**`AutoStoreWidget`** holds a new `Store` of its own, which suits a
self-contained page or flow. Instances shared inside it live as long as that
page:

```dart
class CheckoutPage extends AutoStoreWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.share(checkoutProvider); // disposed when this page leaves
    return CheckoutView(vm: vm);
  }
}
```

If you need a `State`, use `AutoStoreStatefulWidget`.

## With other reactive libraries

store_scope doesn't care which reactive type a view model uses. The pattern is
always the same: put it in the view model, release it in `dispose()`, and let
the page use that library's own builder.

**signals** ([signals](https://pub.dev/packages/signals)):

```dart
class CounterVm extends ViewModel {
  final count = signal(0);

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }
}

SignalBuilder(
  builder: (context) => Text('${space.bind(counterProvider).count.value}'),
)
```

**flutter_bloc**:

```dart
class CounterVm extends ViewModel {
  final cubit = CounterCubit();

  @override
  void dispose() {
    cubit.close();
    super.dispose();
  }
}

BlocBuilder<CounterCubit, int>(
  bloc: space.bind(counterProvider).cubit,
  builder: (context, count) => Text('$count'),
)
```

## Testing

### Swapping in fakes

Use `overrides` to replace a provider with a fake, without changing app code.
Widget tests use `StoreScope(overrides: ...)`; pure Dart tests use
`StoreImpl(overrides: ...)`:

```dart
final repositoryProvider = Provider.shared<Repository>(
  (space) => RealRepository(),
);

testWidgets('shows fake data', (tester) async {
  await tester.pumpWidget(
    StoreScope(
      overrides: [repositoryProvider.overrideWithValue(FakeRepository())],
      child: const MyApp(),
    ),
  );
  // ...
});

test('pure Dart', () {
  final store = StoreImpl(
    overrides: [repositoryProvider.overrideWithValue(FakeRepository())],
  );
  expect(store.share(repositoryProvider), isA<FakeRepository>());
});
```

There are two ways to replace a provider:

- `overrideWithValue(fake)` hands over a ready-made instance. Use this most of
  the time.
- `overrideWith((space) => fake, dispose: ...)` hands over a creator. Use it
  when the fake binds or shares dependencies of its own, because a
  `StoreSpace` only exists inside a creator.

### To test a view model, replace only its dependencies

Replace what the view model depends on and keep the view model real. Its
`init()` and `dispose()` then run exactly as in production:

```dart
final repoProvider = Provider.shared<Repo>((space) => HttpRepo());

final userVmProvider = ViewModelProvider(
  (space) => UserVm(space.share(repoProvider)),
);

// Only Repo is replaced; UserVm is the real one.
StoreScope(
  overrides: [repoProvider.overrideWithValue(FakeRepo())],
  child: const MyApp(),
);
```

### store_scope doesn't call `init()` or `dispose()` on a replaced view model

When a whole view model is replaced with a fake, store_scope only hands it out
where it is needed; it never calls the fake's `init()` or `dispose()`. That is
on purpose: a fake is often created once at the top of a test and shared by
several cases. If store_scope disposed it, the next case would get an object
that was already disposed, and the error would show up far from its cause.
Whoever creates an instance is responsible for its lifecycle.

When you need those calls, make them yourself. If the fake needs no
`StoreSpace`, call them before injecting it:

```dart
final fake = FakeUserVm();
fake.init();               // when init() sets up initial state
addTearDown(fake.dispose); // when it needs cleaning up

StoreScope(
  overrides: [userVmProvider.overrideWithValue(fake)],
  child: const MyApp(),
);
```

If the fake binds dependencies in its `init()`, it needs a `StoreSpace`, so put
both calls in `overrideWith`:

```dart
StoreScope(
  overrides: [
    userVmProvider.overrideWith(
      (space) => FakeUserVm(space)..init(),
      dispose: (vm) => vm.dispose(), // runs when the store disposes the instance
    ),
  ],
  child: const MyApp(),
);
```

With this form, create a **new** instance in the creator rather than returning
one created outside it: the creator may run more than once, and `init()` would
then run twice on the same object.

Two more points:

- Providers with arguments are replaced per argument value:
  `userProvider(42).overrideWithValue(...)` replaces only `userProvider(42)`;
  `userProvider(7)` stays real.
- `overrides` are read once, when the `Store` is created. To change them at
  runtime, give the `StoreScope` a new `key` (or a new `storeOwner`) so it
  creates a new `Store`.

## Lifecycle rules

- A page-lifetime instance counts the scopes that bind it, and is disposed
  when the last of them is gone.
- An app-lifetime instance (`.shared`) is never tied to a page; it lives until
  the `StoreScope` is removed.
- Removing a `StoreScope` disposes every instance in its `Store`, page-lifetime
  and app-lifetime alike.
- A view model's `dispose()` runs when it is disposed, along with the cleanups
  registered through `addCloseable`, `addSubscription` and
  `addKeyedCloseable`.
- Disposal caused by a scope going away runs inside-out: the dependencies an
  instance bound are disposed before its own `dispose()`. Removing a
  `StoreScope` instead disposes instances one by one in creation order, with no
  such cascade. In neither case should you depend on the order of disposal.
- Instances injected through `overrides` are outside these rules: store_scope
  never calls their `init()` or `dispose()`.

## How it differs from other solutions

Riverpod bundles dependency injection with its own reactivity, and its docs
recommend code generation. get_it is a global registry whose instances are not
disposed with pages. GetX is a global registry too, and when a controller is
deleted depends on how routes and Bindings are configured. provider looks
values up by type and has no view-model `init()` / `dispose()`. store_scope
only handles scoped lifetime and dependency injection, and leaves the reactive
type up to you. For a point-by-point comparison, see
[Comparison with alternatives](https://github.com/z-chu/store_scope/blob/main/docs/comparison.md).

## API at a glance

| | |
|---|---|
| `StoreScope({child, overrides, storeOwner})` | Holds a `Store` for the subtree |
| `ViewModelProvider((space) => vm)` | A page-lifetime view model (also `.shared`, `.withArgument*`, `.asShared`) |
| `Provider.from((space) => x, disposer: ...)` | A page-lifetime plain object |
| `Provider.shared((space) => x, disposer: ...)` | An app-lifetime plain object |
| `Provider.withArgument(...)` | A provider with arguments (`…2` to `…6`) |
| `.asShared` | Makes a provider with arguments live with the app |
| `space.bind(p)` | Get an instance that lives with the current scope |
| `store.bindWith(p, listenable)` | Get an instance that lives with any `Listenable` |
| `context.share(p)` / `space.share(p)` / `store.share(p)` | Get an app-lifetime instance |
| `p.overrideWithValue(v)` / `p.overrideWith(...)` | Replace a provider in tests |
| `ScopedStatelessMixin` / `ScopedStateMixin` / `ScopedBuilder` | Get a `StoreSpace` in a widget |
| `AutoStoreWidget` / `AutoStoreStatefulWidget` | A widget that holds a `Store` of its own |
| `DisposeStateNotifier` | A `Listenable` to use as a custom scope |
| `context.store` / `context.storeOrNull` / `context.storeMounted` | Read the nearest `Store` |

## Example

A runnable example is in [`example/`](example). On-device integration tests
covering every feature are in
[`example/integration_test/`](example/integration_test); run them with:

```bash
cd example && flutter test integration_test -d <device-id>
```

## Contributing

Issues and pull requests are welcome. The package has no code generation, and
its only runtime dependencies are Flutter and `equatable`. `flutter test` runs
the unit tests; `flutter test integration_test` in `example/` runs the
on-device tests.

## Learn more

- Interactive docs and Q&A: <https://zread.ai/z-chu/store_scope>
- [License: MIT](LICENSE)
