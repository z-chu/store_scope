# store_scope 全家

三个小巧的 Flutter 包，合起来对应 Android Jetpack 的 ViewModel、LiveData 和 Lifecycle。三个包互不依赖，需要哪个用哪个。

> 📖 English: [README.md](README.md)

| 包 | 做什么 | |
|---|---|---|
| [store_scope](packages/store_scope) | 跟着 widget 树走的依赖注入，自动释放，相当于 ViewModel。不绑定任何响应式方案。 | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [listenable_kit](packages/listenable_kit) | `ValueNotifier` 工具：多源 builder、惰性计算值、可监听的 `List`。自带可见性门控：页面不在屏上时 widget 自动停止监听，类似 LiveData。 | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [ui_state](packages/ui_state) | 加载中 / 成功 / 失败的 sealed 类型，以及一个能跑请求、不怕竞态的 `ValueNotifier`，附带分页。 | [![pub](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state) |

## 组合使用

store_scope 决定 ViewModel **活多久**，listenable_kit 和 ui_state 决定它**装什么**；页面用 `.build` 监听，页面看不见时自动停止监听。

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

切到别的 tab 或在上面 push 一个页面时，`.build` 会摘掉对 `vm.visible` 的监听，没人看的页面就不会重算筛选结果。（tab 用 listenable_kit 的 `VisibilityScope` 标记自己；被路由盖住不需要注册任何东西就能感知。）

## 参与贡献

见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## License

[MIT](LICENSE)
