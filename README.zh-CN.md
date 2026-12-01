[![pub.dev Version (including pre-releases)](https://img.shields.io/pub/v/store_scope?include_prereleases)](https://pub.dev/packages/store_scope)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![zread](https://img.shields.io/badge/Ask_Zread-_.svg?style=flat&color=00b0aa&labelColor=000000&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB3aWR0aD0iMTYiIGhlaWdodD0iMTYiIHZpZXdCb3g9IjAgMCAxNiAxNiIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHBhdGggZD0iTTQuOTYxNTYgMS42MDAxSDIuMjQxNTZDMS44ODgxIDEuNjAwMSAxLjYwMTU2IDEuODg2NjQgMS42MDE1NiAyLjI0MDFWNC45NjAxQzEuNjAxNTYgNS4zMTM1NiAxLjg4ODEgNS42MDAxIDIuMjQxNTYgNS42MDAxSDQuOTYxNTZDNS4zMTUwMiA1LjYwMDEgNS42MDE1NiA1LjMxMzU2IDUuNjAxNTYgNC45NjAxVjIuMjQwMUM1LjYwMTU2IDEuODg2NjQgNS4zMTUwMiAxLjYwMDEgNC45NjE1NiAxLjYwMDFaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00Ljk2MTU2IDEwLjM5OTlIMi4yNDE1NkMxLjg4ODEgMTAuMzk5OSAxLjYwMTU2IDEwLjY4NjQgMS42MDE1NiAxMS4wMzk5VjEzLjc1OTlDMS42MDE1NiAxNC4xMTM0IDEuODg4MSAxNC4zOTk5IDIuMjQxNTYgMTQuMzk5OUg0Ljk2MTU2QzUuMzE1MDIgMTQuMzk5OSA1LjYwMTU2IDE0LjExMzQgNS42MDE1NiAxMy43NTk5VjExLjAzOTlDNS42MDE1NiAxMC42ODY0IDUuMzE1MDIgMTAuMzk5OSA0Ljk2MTU2IDEwLjM5OTlaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik0xMy43NTg0IDEuNjAwMUgxMS4wMzg0QzEwLjY4NSAxLjYwMDEgMTAuMzk4NCAxLjg4NjY0IDEwLjM5ODQgMi4yNDAxVjQuOTYwMUMxMC4zOTg0IDUuMzEzNTYgMTAuNjg1IDUuNjAwMSAxMS4wMzg0IDUuNjAwMUgxMy43NTg0QzE0LjExMTkgNS42MDAxIDE0LjM5ODQgNS4zMTM1NiAxNC4zOTg0IDQuOTYwMVYyLjI0MDFDMTQuMzk4NCAxLjg4NjY0IDE0LjExMTkgMS42MDAxIDEzLjc1ODQgMS42MDAxWiIgZmlsbD0iI2ZmZiIvPgo8cGF0aCBkPSJNNCAxMkwxMiA0TDQgMTJaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00IDEyTDEyIDQiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSIxLjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPgo8L3N2Zz4K&logoColor=ffffff)](https://zread.ai/z-chu/store_scope)

# store_scope

> English: [README.md](README.md)

## 概述

**store_scope** 是给 Flutter 用的 Jetpack 风格 ViewModel：一个作用于 widget 树范围的**依赖注入容器**。ViewModel 随页面创建、随页面释放，不需要代码生成，也没有全局单例。它只解决状态管理里真正棘手的那部分，**作用域生命周期与依赖注入**，刻意不提供自己的响应式模型，状态直接用 Flutter 自带的 `ValueNotifier` 存放。

同一个仓库里还有两个配套包，补上 `ValueNotifier` 在实际项目里缺的东西：**listenable_kit** 提供计算值、多源 builder，以及页面不在屏幕上时自动停止监听的能力（类似 LiveData）；**ui_state_kit** 用一个类型描述网络请求的加载中、成功、失败，并处理请求之间的竞态。三个包互不依赖，可以只用其中一个。

## 心智模型

如果你写过 Android 或 iOS 应用，应该已经熟悉这个模式：一个绑定到页面的 **ViewModel**，页面打开时创建并执行 `init()`，页面关闭时自动清理。store_scope 把这个模式原样带到了 Flutter，里面只有四个概念：

- **ViewModel** 是普通的 Dart 类，页面要用的状态都放在它的字段里，并且有确定的 `init()` / `dispose()`。
- **Provider** 是创建实例的配方。实例活多久（跟着页面，还是跟着整个 App）在定义 provider 的那一行就决定了。
- **StoreScope** 包在 App 最外层，它持有一个 **Store**，所有创建出来的实例都存放在这里。
- 页面通过 **`space.bind(provider)`** 取得 ViewModel。最后一个绑定它的页面离开时，ViewModel 被释放，你不需要在 `State` 里写 `dispose()`。

![页面通过 space.bind 取得 ViewModel；ViewModel 的字段分别是 ValueNotifier、UiStateNotifier 和 ComputedNotifier；ViewModel 通过 space.share 取得 API；值变化时页面重建](docs/images/architecture.zh.svg)

ViewModel 的字段用什么类型，取决于数据从哪来：普通状态用 Flutter 的 `ValueNotifier`；一次网络请求的结果用 ui_state_kit 的 `UiStateNotifier`；由其他字段算出来的值用 listenable_kit 的 `ComputedNotifier`。它们都是 `ValueListenable`，页面监听的方式完全一样。

## 三个包

| 包 | 作用 | |
|---|---|---|
| [store_scope](packages/store_scope) | ViewModel 的生命周期和依赖注入 | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [listenable_kit](packages/listenable_kit) | 计算值、多源 builder、按页面可见性停止监听 | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [ui_state_kit](packages/ui_state_kit) | 异步请求的状态和竞态处理 | [![pub](https://img.shields.io/pub/v/ui_state_kit.svg)](https://pub.dev/packages/ui_state_kit) |

```yaml
dependencies:
  store_scope: ^0.4.3
  listenable_kit: ^0.1.2
  ui_state_kit: ^0.1.0
```

## 快速上手

下面用一个小商店的例子，按顺序介绍三个包怎么配合。

### 1. ViewModel 跟着页面走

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
    // 初始化工作放这里：读参数、发起第一个请求。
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

页面第一次 `bind` 时，ViewModel 被创建并执行 `init()`；页面离开 widget 树时，ViewModel 执行 `dispose()`，在里面把自己持有的资源释放掉。如果多个页面 bind 了同一个 provider，它们共用一个实例，等最后一个页面离开时才释放。

![打开页面时创建 CounterVm 并调用 init()；使用中页面读写它的状态；离开页面时自动调用 dispose()](docs/images/lifecycle.zh.svg)

### 2. 加载数据

一次网络请求总是处在四种状态之一：还没开始（`UiInitial`）、加载中（`UiLoading`）、成功（`UiSuccess`）、失败（`UiFailure`）。ui_state_kit 把它们定义成一个类型 `UiState`，放进普通的 `ValueNotifier` 里就能用。发请求时按顺序手动设置：先设为加载中，请求成功就设为成功，抛了异常就设为失败：

```dart
class ProductsVm extends ViewModel {
  ProductsVm(this._api);
  final ShopApi _api;

  final products = ValueNotifier<UiState<List<Product>>>(const UiInitial());

  @override
  void init() {
    super.init();
    refresh(); // 发起第一个请求
  }

  Future<void> refresh() async {
    products.value = const UiLoading(); // 加载中
    try {
      final list = await _api.fetchProducts();
      products.value = UiSuccess(list); // 成功，把数据放进去
    } catch (error) {
      products.value = UiFailure(error, retry: refresh); // 失败，放进错误和重试的方法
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

![UiInitial 开始请求后进入 UiLoading，成功进入 UiSuccess，出错进入 UiFailure；重试或刷新时回到 UiLoading](docs/images/ui-state.zh.svg)

页面根据状态显示不同的内容：

```dart
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.products,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is UiFailure<List<Product>>) {
      return TextButton(onPressed: state.retry, child: const Text('重试'));
    }
    if (state.isSuccess) {
      return ProductList(state.value!);
    }
    return const SizedBox(); // 还没开始加载
  },
)
```

上面的写法有一个漏洞：如果连续刷新两次，先发出的请求比后发出的晚回来，就会把新数据盖掉。ui_state_kit 的 `UiStateNotifier` 提供了 `run` 方法，做的就是上面这几步，同时处理了这个问题，用法见 [ui_state_kit 的文档](packages/ui_state_kit/README.zh-CN.md)。

### 3. 派生值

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

### 4. 页面不可见时停止监听

底部导航一般用 `IndexedStack`。它会把所有 tab 都留在 widget 树里，看不见的 tab 照样在监听数据、照样在重建。

第一步，在放底部导航的页面里，用 `VisibilityScope` 把每个 tab 包起来：

```dart
class _HomePageState extends State<HomePage> {
  // 当前选中的 tab。VisibilityScope 要监听它，所以用 ValueNotifier，不用 int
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
          BottomNavigationBarItem(icon: Icon(Icons.store), label: '商品'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt), label: '订单'),
        ],
      ),
    );
  }
}
```

`VisibilityScope.indexed(index: 0, currentIndex: tab, ...)` 的意思是：`tab.value` 等于 0 时，这个 tab 在屏上。

第二步，在 `ProductsPage` 里，把上一节的 `ValueListenableBuilder` 换成 listenable_kit 的 `GatedValueListenableBuilder`。参数完全一样，只改类名：

```dart
// 之前
ValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // 按 state 返回不同的 widget
  },
)

// 之后
GatedValueListenableBuilder<UiState<List<Product>>>(
  valueListenable: vm.visibleProducts,
  builder: (context, state, child) {
    // 按 state 返回不同的 widget，代码照搬
  },
)
```

`GatedValueListenableBuilder` 不需要你传任何和可见性有关的参数。它会沿着 widget 树往上，找到最近的 `VisibilityScope`，也就是包着 `ProductsPage` 的那一个，然后：

- 切到「订单」：`ProductsPage` 还留在 `IndexedStack` 里，但 `GatedValueListenableBuilder` 不再监听 `visibleProducts`。`visibleProducts` 没有了监听者，也就不再计算。
- 切回「商品」：它重新开始监听，并用最新的值重建一次。

如果用的是 Flutter 自带的 `ValueListenableBuilder`，切走以后它还会一直监听、一直重建。

![Tab 1 在屏上时监听中，数据变了就重建；切到 Tab 2 后，Tab 1 仍在 IndexedStack 里，但已暂停，不监听也不计算；切回时用最新数据重建一次](docs/images/tabs.zh.svg)

页面被新打开的整页路由完全盖住，或者 App 退到后台时，`GatedValueListenableBuilder` 也会停止监听。dialog 和 bottom sheet 没有完全盖住页面，不算。这些都不需要额外写代码：判断「被盖住」用的是 Flutter 自带的 `TickerMode`，不需要注册 `NavigatorObserver`。

### 5. 跨页面共享

购物车需要在页面之间保留，所以用 `.shared` 定义，它的生命周期跟 `StoreScope` 一样长：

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

详情页要按商品 id 区分，可以给 provider 加参数，每个 id 对应一个独立的实例：

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

如果项目里已经用 get_it 管理全局服务，也可以继续用它管全局，store_scope 只管页面的 ViewModel，provider 里直接写 `ProductsVm(getIt<ShopApi>())`。具体分工见[与替代方案对比](docs/comparison.zh-CN.md#和-store_scope-一起用)。

| 生命周期 | 定义 | 获取 |
|---|---|---|
| 跟随页面 | `ViewModelProvider(...)` | `space.bind(p)` |
| 跟随 App | `ViewModelProvider.shared(...)` | `context.share(p)` |
| 每个参数一个实例 | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

### 6. 测试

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

同样的事情，三种写法。包括 provider、get_it 在内的完整对比，见[与替代方案对比](docs/comparison.zh-CN.md)。

| | GetX | Riverpod | 这里 |
|---|---|---|---|
| 存一个值 | `0.obs` | `Notifier` 加 provider | `ValueNotifier(0)` |
| 在界面上显示 | `Obx(() => …)` | `ConsumerWidget` 里 `ref.watch(…)` | `ValueListenableBuilder` |
| 派生值 | worker，或 `Obx` 里的 getter | 另一个 provider | `ComputedNotifier` |
| 跟随页面释放 | `Get.put` / Bindings | `autoDispose` | `space.bind(…)` |
| 获取依赖 | `Get.find()` | `ref.read(…)` | `space.share(…)` |
| 加载、出错 | `StateMixin` / `RxStatus` | `AsyncValue` | `UiState` |

区别主要在状态本身：这里用的是 Flutter 自带的 `ValueNotifier`，store_scope 只负责创建和释放。如果项目里已经在用 bloc 或 signals，也可以把它们放进 ViewModel，由 store_scope 管理生命周期，具体写法见 [store_scope 的文档](packages/store_scope/README.zh-CN.md#搭配其他响应式库)。

## 更多

- 交互式文档与问答：<https://zread.ai/z-chu/store_scope>
- [与替代方案对比](docs/comparison.zh-CN.md)：和 Riverpod、provider、get_it、GetX 逐项对照，以及怎么选。
- [store_scope](packages/store_scope/README.zh-CN.md)：作用域、生命周期、带参数的 provider、依赖级联释放、测试替身。
- [listenable_kit](packages/listenable_kit/README.zh-CN.md)：`TabBarView` 和 `PageView` 里的可见性、多源 builder、ViewModel 里的轮询怎么处理。
- [ui_state_kit](packages/ui_state_kit/README.zh-CN.md)：`run`、`push`、`cancel`、`reset` 的规则，以及分页。
- 每个包的 `example/` 目录里有可以直接运行的示例。

参与贡献见 [CONTRIBUTING.md](CONTRIBUTING.md)。License：[MIT](LICENSE)。
