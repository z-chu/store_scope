# Comparison with alternatives

> 中文版：[comparison.zh-CN.md](comparison.zh-CN.md)

Choosing state management and dependency injection in Flutter means choosing
among packages that each bundle a philosophy, and often their own reactivity
model, a code generation pipeline, or a convention of global state. This page
maps store_scope against the most widely used alternatives, so you can decide
based on **what each library actually does**, not on what it claims to do.

## The core question: what are you solving?

What is usually called "state management" is really two separate problems:

- **Lifetime**: which objects exist, for how long, and who cleans them up. In
  a world scoped by the widget tree, this is the genuinely hard part. A view
  model that outlives its page leaks memory; one that dies before it crashes
  the app.
- **Reactivity**: how the UI learns that state changed. This one is solved,
  many times over: `ValueNotifier`, `ChangeNotifier`, signals,
  `StreamBuilder`, Bloc. Pick any.

store_scope separates the two. It solves lifetime with a dependency injection
container scoped to the widget tree and disposed by reference counting, and it
**deliberately ships no reactivity of its own**. You keep your
`ValueNotifier`, your signals, your Bloc; store_scope makes sure they are
created and disposed at the right time.

## How each alternative works, and where it differs

### Riverpod

Riverpod is a compile-safe dependency injection and reactivity framework.
`ref.watch`, `ref.listen` and `AsyncValue` form a complete reactive layer. It
is powerful, and it is opinionated: with Riverpod, your state layer speaks
`AsyncValue` and your widgets speak `ref.watch`.

Differences from store_scope:

- **Code generation is the recommended path.** Riverpod's documentation
  recommends defining providers with the `@riverpod` annotation and
  `riverpod_generator`. store_scope uses plain Dart constructors: no build
  step, no generated files.
- **No view-model lifecycle.** A Riverpod `Notifier` initialises in `build()`,
  and cleanup is registered piece by piece with `ref.onDispose`. A store_scope
  `ViewModel` has a fixed `init()` / `dispose()`; resources are registered once
  with `addCloseable` / `addSubscription` and released together.
- **Reactivity comes bundled.** In Riverpod, `ref.watch` rebuilds widgets and
  `AsyncValue` wraps async state. In store_scope, a view model holds whatever
  reactive type you like (`ValueNotifier`, signals, Bloc) and the page uses
  that type's own builder (`ValueListenableBuilder`, `Watch`, `BlocBuilder`).
- **Disposal follows a different signal.** Riverpod's `autoDispose` asks "is
  anyone still listening?" and disposes once nobody watches. store_scope asks
  "is any scope still bound to it?": several widgets can bind the same
  instance, and it is disposed when the last of them leaves, whether or not
  anything is listening.

### provider (package:provider)

The original Flutter DI widget. `Provider<T>` puts a value into the widget
tree, and descendants look it up by **type**. It is simple and everywhere, but
its design predates the idea of a DI container.

Differences from store_scope:

- **Looked up by type, not by definition.** Two `Repository` values in the
  same subtree need wrapper types or nested providers to tell them apart. A
  store_scope provider is identified by its **definition object** (a top-level
  `final`), so any number of instances of the same type coexist naturally.
- **Composing dependencies means nesting and proxying.** When a `UserService`
  needs a `Repository`, you connect them with `ProxyProvider` or similar, and
  mind their order in the widget tree. A store_scope provider receives a
  `StoreSpace` and calls `space.bind(childProvider)`; the bound dependency is
  released together with it.
- **No view-model lifecycle.** `ChangeNotifierProvider` calls
  `ChangeNotifier.dispose()`, but there is no `init()` hook, no single place to
  register resources like `addCloseable` / `addSubscription`, and no guarantee
  that dependencies are released before their owner.
- **Cleanup is yours to write.** For anything that isn't a `ChangeNotifier`,
  you write the cleanup in the `dispose:` parameter. store_scope reference-counts
  every instance and disposes it exactly when its last scope is gone.

### get_it (often with injectable)

get_it is a classic service locator: register at startup, resolve anywhere by
type. At heart it is a global `Map<Type, Factory>`. injectable adds code
generation for the registrations.

Differences from store_scope:

- **Global by design.** Every lookup hits the same global registry. get_it
  does have `pushNewScope` / `popScope`, but you push and pop them by hand;
  they have nothing to do with the widget tree. store_scope keeps instances in
  a `StoreScope` inside the widget tree; separate `StoreScope` subtrees have
  separate storage, and there is no global singleton.
- **No widget-tree lifetime.** An instance lives until you unregister it or the
  app exits; there is no notion of "dispose it when the page leaves".
  store_scope binds instances to scopes that end with their widgets.
- **No automatic disposal.** Calling `dispose()` is up to you. store_scope runs
  `ViewModel.dispose()` and every registered cleanup callback when the bound
  scope ends or the store unmounts.
- **Arguments create instances but don't key them.** `registerFactoryParam`
  passes arguments when creating an instance, but creates a new one each time;
  reusing one instance per argument needs your own cache or named
  registrations. store_scope's `Provider.withArgument` keys instances by the
  argument's **value**: `userProvider(42)` and `userProvider(7)` are two
  instances, the same id always gives the same one, and `List` / `Map` / `Set`
  arguments are compared by content.

#### Using it together with store_scope

get_it and store_scope don't compete: one handles what is global, the other
what belongs to a page, and they split the work well in the same project.

- **get_it** holds what has nothing to do with pages and lives from app start
  to exit: the network client, the database, repositories, long-running
  services. They can be reached outside the widget tree too, e.g. in
  background tasks or push notification handlers.
- **store_scope** holds the pages' view models: created and disposed with
  their pages, shared between pages when needed.

A view model's provider takes the global services it needs straight from
get_it:

```dart
final getIt = GetIt.instance;

void main() {
  // Global services: registered at startup, alive until the app exits.
  getIt.registerLazySingleton<ShopApi>(() => ShopApi());
  getIt.registerLazySingleton<CartService>(() => CartService(getIt<ShopApi>()));

  runApp(const StoreScope(child: ShopApp()));
}

// A page's view model: created and disposed by store_scope, its
// dependencies taken from get_it.
final productsProvider = ViewModelProvider(
  (space) => ProductsVm(getIt<ShopApi>(), getIt<CartService>()),
);
```

With this split, everything global is registered in get_it, so there's no need
to define it again with store_scope's `Provider.shared`; each thing lives in
one place. In tests, swap the global services in get_it for fakes and keep the
view models real.

### GetX

GetX bundles dependency injection, reactivity, routing and utilities into one
package. The `Get.put` / `Get.find` locator with `Obx` / `GetBuilder` makes
quick prototypes very convenient.

Differences from store_scope:

- **A global locator.** `Get.put` and `Get.find` work on one global registry;
  there are no independent scopes. store_scope keeps instances in a `Store`
  inside the widget tree, with no global state.
- **Reactivity comes bundled.** `Obx` and `.obs` are the GetX way; mixing in
  other reactive types is awkward. store_scope doesn't care about reactivity:
  `ValueNotifier`, signals or Bloc all work inside a view model.
- **Controller lifetime depends on configuration.** `GetxController` has
  `onInit()` / `onClose()`, but when it is deleted depends on routes,
  `Bindings` and the `SmartManagement` setting; get it wrong and a controller is
  deleted too early or never. store_scope's reference counting is structural:
  `space.bind` increments, a scope ending decrements, and the instance is
  disposed at zero. There is nothing to configure.
- **No disposal order between dependencies.** One controller can `Get.find`
  another, but nothing guarantees which is released first. store_scope
  releases inside-out: when a scope ends, every dependency an instance bound
  with `space.bind` is released before the instance's own `dispose()` runs.

## Summary

| | store_scope | Riverpod | provider | get_it | GetX |
|---|:---:|:---:|:---:|:---:|:---:|
| Disposed with the widget tree | yes | yes (autoDispose) | partly | no | depends on config |
| Composed dependencies, released with their owner | yes | yes | via ProxyProvider | by hand | by hand |
| View-model `init` / `dispose` | yes | `build` + `ref.onDispose` | no | no | `onInit` / `onClose` |
| One instance per argument | yes | yes (family) | no | your own cache | via tags |
| No code generation | yes | optional, but recommended | yes | needed with injectable | yes |
| Reactivity-agnostic | yes | no | leans on ChangeNotifier | yes | no |
| No global singletons | yes | yes | yes | no | no |
| Swapping dependencies in tests | `overrides` | `overrides` | wrap a provider | re-register | re-put |

## How to choose

- You want **one framework for everything**, routing and utilities included,
  and accept its way of writing code: GetX.
- You already use Riverpod, like `AsyncValue` and compile-time checks, and
  don't mind code generation: staying with Riverpod is fine.
- You only pass a few values down the widget tree, with no dependency
  composition or lifetime management: provider is enough.
- You already manage global services with get_it: keep it for those and let
  store_scope handle the pages' view models; see
  [using them together](#using-it-together-with-store_scope).
- You want **page-level view models, automatic disposal and dependency
  composition, while keeping the reactivity you chose**: that is exactly what
  store_scope does. Together with [listenable_kit](../packages/listenable_kit/README.md)
  and [ui_state_kit](../packages/ui_state_kit/README.md) from this repository, Flutter's
  own `ValueNotifier` covers most needs.
