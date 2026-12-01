# store_scope

**用 Flutter 自带的东西做状态管理。**
ViewModel 跟着页面创建、跟着页面释放；状态就用普通的 `ValueNotifier`。不用再学一套新东西。

> 📖 English: [README.md](README.md)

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
    final vm = space.bind(counterProvider); // 页面打开时创建，
    return vm.count.build(                  // 页面关闭时释放
      (count) => TextButton(onPressed: vm.increment, child: Text('$count')),
    );
  }
}
```

核心就这么多。没有 `Get.put`，没有 `ref.watch`，没有 `.obs`，也不用生成代码。会用 `ValueNotifier`，就已经会了一大半。

---

## 三个小包

三个包各自都能单独用；合起来，就是 Android 开发者熟悉的 ViewModel + LiveData。

| 包 | 提供什么 | |
|---|---|---|
| [**store_scope**](packages/store_scope) | 跟着页面创建、跟着页面释放的 `ViewModel`，以及给它注入依赖的容器。 | [![pub](https://img.shields.io/pub/v/store_scope.svg)](https://pub.dev/packages/store_scope) |
| [**listenable_kit**](packages/listenable_kit) | 给 `ValueNotifier` 用的 `.build`、`.computed` 等工具；页面不在屏上时，widget 自动停止监听。 | [![pub](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit) |
| [**ui_state**](packages/ui_state) | 用一个 sealed 类型表示加载中、成功、失败，再加一个跑请求不怕竞态的 notifier。 | [![pub](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state) |

```mermaid
flowchart LR
    Page["📱 页面<br/>vm.field.build(...)"]
    VM["🧠 ViewModel<br/>ValueNotifier 字段"]
    Api["🌐 Repository / API"]
    Page -- "space.bind" --> VM
    VM -- "space.share" --> Api
    VM -. "通知" .-> Page
```

页面向 store_scope 要 ViewModel，ViewModel 再要它依赖的东西，数据变了就通知页面。整个架构就是这样。

```yaml
dependencies:
  store_scope: ^0.4.1
  listenable_kit: ^0.1.0
  ui_state: ^0.1.0
```

---

## 一步一步来

下面做一个小商店：商品列表（能搜索）、购物车角标、商品详情页。每一步只加一个新概念。

### 第 1 步：会自己收拾的 ViewModel

在 App 最外层包一次：

```dart
void main() => runApp(const StoreScope(child: ShopApp()));
```

ViewModel 就是一个普通的类；provider 说明它怎么创建：

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);

  @override
  void init() {
    super.init();
    addCloseable(count.dispose); // ViewModel 释放时自动执行
  }

  void increment() => count.value++;
}

final counterProvider = ViewModelProvider((space) => CounterVm());
```

页面用 `space.bind` 拿到它，`dispose()` 从来不用自己调：

```mermaid
sequenceDiagram
    actor User as 用户
    participant Page as CounterPage
    participant Store as store_scope
    participant VM as CounterVm
    User->>Page: 打开页面
    Page->>Store: space.bind(counterProvider)
    Store->>VM: 创建，然后 init()
    Note over Page,VM: 页面使用 vm.count ...
    User->>Page: 离开页面
    Page->>Store: 页面的作用域结束
    Store->>VM: dispose()，执行所有 addCloseable
```

两个页面 bind 同一个 provider，拿到的是同一个实例；**最后一个**页面离开时才释放。

### 第 2 步：加载数据，四种状态，零样板

加载数据总是那一套：先转圈，然后显示数据，或者显示错误加一个重试按钮。`UiState` 给这几种状态起了名字，`UiStateNotifier.run` 替你在它们之间切换：

```mermaid
stateDiagram-v2
    direction LR
    [*] --> UiInitial
    UiInitial --> UiLoading: run
    UiLoading --> UiSuccess: 成功
    UiLoading --> UiFailure: 抛异常
    UiFailure --> UiLoading: retry
    UiSuccess --> UiLoading: 再次 run，保留旧数据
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

页面上就是一个 `switch`，漏写了哪种状态，编译器会提醒你：

```dart
vm.products.build((state) => switch (state) {
  UiInitial() || UiLoading() => const Center(child: CircularProgressIndicator()),
  UiSuccess(:final value) => ProductList(value),
  UiFailure(:final retry) => TextButton(onPressed: retry, child: const Text('重试')),
})
```

不用写 `try`/`catch`，也不用维护 `isLoading`。用户连着下拉刷新两次，先发出的慢请求也盖不掉后一次的结果。

### 第 3 步：派生值，搜索不用手动同步

加一个搜索框。显示的列表取决于两样东西：商品和搜索词。用 `.computed` 把它们合起来：

```dart
// 写在 ProductsVm 里：
final query = ValueNotifier('');

late final visibleProducts = (products, query).computed(
  (state, q) => state.mapValue(
    (list) => list.where((p) => p.name.contains(q)).toList(),
  ),
);
```

```dart
// 页面上：
TextField(onChanged: (q) => vm.query.value = q)

vm.visibleProducts.build((state) => switch (state) { /* 同上 */ })
```

任何一个输入变了，`visibleProducts` 就重新计算，列表跟着重建。不用手动连线，也不用记得取消订阅。

### 第 4 步：看不见的页面不干活

把商店放进底部导航栏。`IndexedStack` 会让每个 tab 都一直活着，所以平时连看不见的 tab 也在不停重建。告诉每个 tab 它什么时候在屏上：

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

从此商品 tab 里所有的 `.build`，在 tab 看不见时都会停止监听：

```mermaid
sequenceDiagram
    participant Data as products / query
    participant Derived as visibleProducts
    participant UI as 页面上的 .build
    Note over UI: tab 在屏上
    Data->>Derived: 变了
    Derived->>UI: 重建
    Note over UI: 用户切走：UI 停止监听
    Data->>Data: 照常更新，但没人去过滤
    Note over UI: 用户切回来
    UI->>Derived: 读最新值，重建一次
```

上面盖了一个新页面、或者 App 退到后台，也是同样的效果。不用注册路由观察者：Flutter 本来就会让被盖住的页面停掉动画，`VisibilityScope` 听的就是这个信号。

### 第 5 步：跨页面共享

购物车在页面跳转之间不能丢，让它和 App 活得一样久，用 `.shared`：

```dart
class CartVm extends ViewModel {
  final items = ListNotifier<Product>();
  void add(Product p) => items.add(p);
}

final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

任何 widget 都能拿到它：

```dart
final cart = context.share(cartProvider);
cart.items.build((items) => Badge(
  label: Text('${items.length}'),
  child: const Icon(Icons.shopping_cart),
))
```

详情页需要知道是**哪一个**商品，就给 provider 加个参数，每个 id 各有一个 ViewModel：

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id, space.share(shopApiProvider)),
);

final vm = space.bind(productDetailProvider(productId));
```

| 要活多久？ | 怎么定义 | 怎么拿 |
|---|---|---|
| 和页面一样久 | `ViewModelProvider(...)` | `space.bind(p)` |
| 和 App 一样久 | `ViewModelProvider.shared(...)` | `context.share(p)` |
| 每个参数一个 | `ViewModelProvider.withArgument(...)` | `space.bind(p(arg))` |

### 第 6 步：测试时只换一块

把 API 换成假的，上面所有 ViewModel 都照真实逻辑运行：

```dart
await tester.pumpWidget(
  StoreScope(
    overrides: [shopApiProvider.overrideWithValue(FakeShopApi())],
    child: const ShopApp(),
  ),
);
```

---

## 你省下了什么

GetX 和 Riverpod 都是很强的库，但它们各自带着一整套世界观：怎么存状态、怎么读状态、怎么找依赖，Riverpod 还可以选择生成代码。这里的状态就是 Flutter 自带的 `ValueNotifier`：

| 想做的事 | GetX | Riverpod | 这里 |
|---|---|---|---|
| 存一个值 | `0.obs` | 一个 `Notifier` 加一个 provider | `ValueNotifier(0)` |
| 显示它 | `Obx(() => …)` | 在 `ConsumerWidget` 里 `ref.watch(…)` | `value.build(…)` |
| 派生一个值 | worker，或在 `Obx` 里写 getter | 再写一个 provider | `.computed(…)` |
| 让 controller 跟着页面走 | `Get.put` / bindings | `autoDispose` provider | `space.bind(…)` |
| 找依赖 | 任何地方 `Get.find()` | `ref.read(…)` | `space.share(…)` |
| 显示加载中、出错 | `StateMixin` / `RxStatus` | `AsyncValue` | `UiState` 加 `switch` |

要学的只有三个名字：`ViewModel`、provider、`space.bind`。其余都是你已经会的 Flutter，是能在调试器里一步步跟进去的普通 Dart 代码。

已经在用 bloc 或 signals？store_scope 不管 ViewModel 里装的是什么：响应式类型照用你的，生命周期交给 store_scope（[怎么做](packages/store_scope/README.zh-CN.md)）。

---

## 深入了解

- [store_scope](packages/store_scope/README.zh-CN.md)：作用域、生命周期、带参数的 provider、依赖级联释放、测试替身。
- [listenable_kit](packages/listenable_kit/README.md)：tab、`TabBarView`、`PageView` 里的可见性，多源 builder，ViewModel 和轮询。
- [ui_state](packages/ui_state/README.md)：`run`、`push`、`cancel`、`reset` 之间谁说了算；分页。
- 每个包的 `example/` 目录里都有能直接运行的示例。

## 参与贡献

见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## License

[MIT](LICENSE)
