# store_scope family

Three small Flutter packages that together cover what Jetpack's ViewModel,
LiveData and Lifecycle do on Android. Each one stands alone — none depends on
another — so take only what you need.

> 📖 中文版见 [README.zh-CN.md](README.zh-CN.md)

| Package | What it does | |
|---|---|---|
| [store_scope](packages/store_scope) | Widget-tree-scoped dependency injection with automatic disposal — the ViewModel part. Bring your own reactivity. | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [listenable_kit](packages/listenable_kit) | `ValueNotifier` tools — multi-source builders, lazy computed values, a listenable `List` — with visibility gating: widgets stop listening while their page is off screen, like LiveData. | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [ui_state](packages/ui_state) | A sealed loading / success / failure type and a `ValueNotifier` that runs requests without races, plus pagination. | [![pub](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state) |

## Using them together

store_scope decides **how long** a view model lives; listenable_kit and
ui_state shape **what it holds**; the page listens with `.build`, which stops
listening while the page is hidden.

```dart
// The view model: store_scope owns its lifetime,
// listenable_kit and ui_state shape its fields.
class OrdersVm extends ViewModel {
  final orders = UiStateNotifier<List<Order>>();
  final filter = ValueNotifier(OrderFilter.all);

  // Lazy: computed only while a page on screen listens.
  late final visible = (orders, filter).computed(
    (state, f) => state.mapValue((list) => list.where(f.matches).toList()),
  );

  @override
  void init() {
    super.init();
    addCloseable(orders.dispose);
    addCloseable(filter.dispose);
    orders.run(api.fetchOrders);
  }
}

final ordersProvider = ViewModelProvider<OrdersVm>((space) => OrdersVm());

// The page: bind the view model, listen with .build.
class OrdersPage extends StatelessWidget with ScopedStatelessMixin {
  const OrdersPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(ordersProvider);
    return vm.visible.build((state) => switch (state) {
      UiInitial() => const SizedBox.shrink(),
      UiLoading() => const OrdersSkeleton(),
      UiSuccess(:final value) => OrderList(value),
      UiFailure(:final retry) => ErrorRetry(onRetry: retry),
    });
  }
}
```

While another tab is selected or a page is pushed on top, `.build` lets go of
`vm.visible`, so the filter isn't recomputed for a page nobody sees. (Tabs mark
themselves with listenable_kit's `VisibilityScope`; covering routes are
detected with nothing to register.)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
