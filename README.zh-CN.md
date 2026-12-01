# store_scope

这个仓库里有三个 Flutter 包，用 Flutter 自带的 `ValueNotifier` 做状态管理：

- [store_scope](packages/store_scope)：管理 ViewModel 的生命周期和依赖注入。ViewModel 在页面打开时创建，页面关闭时释放。
- [listenable_kit](packages/listenable_kit)：`ValueNotifier` 的配套工具，比如计算值、多源 builder。页面不在屏幕上时，它的 builder 会自动停止监听。
- [ui_state](packages/ui_state)：用一个 sealed 类型表示异步请求的状态（加载中、成功、失败），并负责发请求和处理竞态。

三个包互不依赖，可以只用其中一个。

> English: [README.md](README.md)

```yaml
dependencies:
  store_scope: ^0.4.1
  listenable_kit: ^0.1.0
  ui_state: ^0.1.0
```

下面用一个小商店的例子，按顺序介绍它们怎么配合。

## 1. ViewModel 跟着页面走

在 App 最外层包一个 `StoreScope`：

```dart
void main() => runApp(const StoreScope(child: ShopApp()));
```

ViewModel 是普通的类，状态放在 `ValueNotifier` 里。provider 描述怎么创建它：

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

页面用 `space.bind` 取到 ViewModel，再用 Flutter 自带的 `ValueListenableBuilder` 显示数字：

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

页面第一次 `bind` 时，ViewModel 被创建并执行 `init()`；页面离开 widget 树时，ViewModel 执行 `dispose()`，`addCloseable` 注册的回调也会一并执行。如果多个页面 bind 了同一个 provider，它们共用一个实例，等最后一个页面离开时才释放。

```mermaid
sequenceDiagram
    participant Page as CounterPage
    participant Store as store_scope
    participant VM as CounterVm
    Page->>Store: space.bind(counterProvider)
    Store->>VM: 创建，调用 init()
    Note over Page,VM: 页面使用 vm.count
    Page->>Store: 页面离开 widget 树
    Store->>VM: 调用 dispose() 和 addCloseable 的回调
```

## 2. 加载数据

`UiStateNotifier` 用来保存一次请求的状态：还没开始（`UiInitial`）、加载中（`UiLoading`）、成功（`UiSuccess`）、失败（`UiFailure`）。调用 `run` 并传入加载数据的函数，它会先把状态设为加载中，然后调用这个函数，最后根据结果设为成功或失败：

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

页面根据状态显示不同的内容：

```dart
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.products,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.isFailure) {
      return TextButton(onPressed: vm.refresh, child: const Text('重试'));
    }
    if (state.isSuccess) {
      return ProductList(state.value!);
    }
    return const SizedBox(); // 还没开始加载
  },
)
```

如果连续调用两次 `refresh`，以后一次为准：先发出的请求就算更晚返回，结果也会被丢弃，不会盖掉新数据。

## 3. 派生值

给商品列表加一个搜索框。要显示的列表由两样东西决定：商品和搜索词。用 `ComputedNotifier2` 把它们组合起来，任何一个变了，它就重新计算：

```dart
// ProductsVm 里
final query = ValueNotifier('');

late final visibleProducts = ComputedNotifier2(
  source1: products,
  source2: query,
  compute: (UiState<List<Product>> state, String q) {
    if (!state.isSuccess) {
      return state; // 加载中或失败时原样返回
    }
    final filtered = state.value!.where((p) => p.name.contains(q)).toList();
    return UiSuccess(filtered);
  },
);
```

页面改成监听 `visibleProducts`，搜索框修改 `query`：

```dart
TextField(onChanged: (q) => vm.query.value = q)

ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // 和上一节一样
  },
)
```

`visibleProducts` 是惰性的：没有人监听它时，它也不会去监听 `products` 和 `query`。

## 4. 页面不可见时停止监听

底部导航通常用 `IndexedStack`，所有 tab 会同时留在 widget 树里，看不见的 tab 也照样在重建。用 `VisibilityScope` 标出每个 tab：

```dart
final tab = ValueNotifier(0); // 当前选中的 tab，放在 State 里

IndexedStack(
  index: tab.value,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tab, child: const ProductsPage()),
    VisibilityScope.indexed(index: 1, currentIndex: tab, child: const OrdersPage()),
  ],
)
```

然后在 tab 里把 `ValueListenableBuilder` 换成 listenable_kit 的 `.build`，builder 里的代码不用改：

```dart
vm.visibleProducts.build((state) {
  // 和上一节 builder 里的代码一样
})
```

`.build` 和 `ValueListenableBuilder` 的区别在于：商品 tab 被切走后，它会停止监听 `visibleProducts`；`visibleProducts` 没有了监听者，也就不再计算。切回来时，`.build` 用最新的值重建一次。

```mermaid
sequenceDiagram
    participant Data as products / query
    participant Derived as visibleProducts
    participant UI as 页面上的 .build
    Data->>Derived: 数据变化
    Derived->>UI: 重建
    Note over UI: 切到别的 tab，停止监听
    Data->>Data: 数据继续更新，visibleProducts 不计算
    Note over UI: 切回来
    UI->>Derived: 读取当前值，重建一次
```

页面被新路由盖住、App 退到后台时也是一样。判断「被路由盖住」用的是 Flutter 本身的 `TickerMode`，所以不需要注册 `NavigatorObserver`。

## 5. 跨页面共享

购物车需要在页面之间保留，所以用 `.shared` 定义，它的生命周期跟 `StoreScope` 一样长：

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

详情页要按商品 id 区分，可以给 provider 加参数，每个 id 对应一个独立的实例：

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

| 生命周期 | 定义 | 获取 |
|---|---|---|
| 跟随页面 | `ViewModelProvider(...)` | `space.bind(p)` |
| 跟随 App | `ViewModelProvider.shared(...)` | `context.share(p)` |
| 每个参数一个实例 | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

## 6. 测试

用 `overrides` 把 API 换成假实现，ViewModel 还是用真实的：

```dart
await tester.pumpWidget(
  StoreScope(
    overrides: [shopApiProvider.overrideWithValue(FakeShopApi())],
    child: const ShopApp(),
  ),
);
```

## 和 GetX、Riverpod 的对照

同样的事情，三种写法：

| | GetX | Riverpod | 这里 |
|---|---|---|---|
| 存一个值 | `0.obs` | `Notifier` 加 provider | `ValueNotifier(0)` |
| 在界面上显示 | `Obx(() => …)` | `ConsumerWidget` 里 `ref.watch(…)` | `ValueListenableBuilder` |
| 派生值 | worker，或 `Obx` 里的 getter | 另一个 provider | `ComputedNotifier` |
| 跟随页面释放 | `Get.put` / Bindings | `autoDispose` | `space.bind(…)` |
| 获取依赖 | `Get.find()` | `ref.read(…)` | `space.share(…)` |
| 加载、出错 | `StateMixin` / `RxStatus` | `AsyncValue` | `UiState` |

区别主要在状态本身：这里用的是 Flutter 自带的 `ValueNotifier`，store_scope 只负责创建和释放。如果项目里已经在用 bloc 或 signals，也可以把它们放进 ViewModel，由 store_scope 管理生命周期，具体写法见 [store_scope 的文档](packages/store_scope/README.zh-CN.md)。

## 更多

- [store_scope](packages/store_scope/README.zh-CN.md)：作用域、生命周期、带参数的 provider、依赖级联释放、测试替身。
- [listenable_kit](packages/listenable_kit/README.zh-CN.md)：`TabBarView` 和 `PageView` 里的可见性、多源 builder、ViewModel 里的轮询怎么处理。
- [ui_state](packages/ui_state/README.zh-CN.md)：`run`、`push`、`cancel`、`reset` 的规则，以及分页。
- 每个包的 `example/` 目录里有可以直接运行的示例。

参与贡献见 [CONTRIBUTING.md](CONTRIBUTING.md)。License：[MIT](LICENSE)。
