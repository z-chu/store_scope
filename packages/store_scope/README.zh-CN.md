[![pub.dev Version (including pre-releases)](https://img.shields.io/pub/v/store_scope?include_prereleases)](https://pub.dev/packages/store_scope)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![zread](https://img.shields.io/badge/Ask_Zread-_.svg?style=flat&color=00b0aa&labelColor=000000&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB3aWR0aD0iMTYiIGhlaWdodD0iMTYiIHZpZXdCb3g9IjAgMCAxNiAxNiIgZmlsbD0ibm9uZSIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj4KPHBhdGggZD0iTTQuOTYxNTYgMS42MDAxSDIuMjQxNTZDMS44ODgxIDEuNjAwMSAxLjYwMTU2IDEuODg2NjQgMS42MDE1NiAyLjI0MDFWNC45NjAxQzEuNjAxNTYgNS4zMTM1NiAxLjg4ODEgNS42MDAxIDIuMjQxNTYgNS42MDAxSDQuOTYxNTZDNS4zMTUwMiA1LjYwMDEgNS42MDE1NiA1LjMxMzU2IDUuNjAxNTYgNC45NjAxVjIuMjQwMUM1LjYwMTU2IDEuODg2NjQgNS4zMTUwMiAxLjYwMDEgNC45NjE1NiAxLjYwMDFaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00Ljk2MTU2IDEwLjM5OTlIMi4yNDE1NkMxLjg4ODEgMTAuMzk5OSAxLjYwMTU2IDEwLjY4NjQgMS42MDE1NiAxMS4wMzk5VjEzLjc1OTlDMS42MDE1NiAxNC4xMTM0IDEuODg4MSAxNC4zOTk5IDIuMjQxNTYgMTQuMzk5OUg0Ljk2MTU2QzUuMzE1MDIgMTQuMzk5OSA1LjYwMTU2IDE0LjExMzQgNS42MDE1NiAxMy43NTk5VjExLjAzOTlDNS42MDE1NiAxMC42ODY0IDUuMzE1MDIgMTAuMzk5OSA0Ljk2MTU2IDEwLjM5OTlaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik0xMy43NTg0IDEuNjAwMUgxMS4wMzg0QzEwLjY4NSAxLjYwMDEgMTAuMzk4NCAxLjg4NjY0IDEwLjM5ODQgMi4yNDAxVjQuOTYwMUMxMC4zOTg0IDUuMzEzNTYgMTAuNjg1IDUuNjAwMSAxMS4wMzg0IDUuNjAwMUgxMy43NTg0QzE0LjExMTkgNS42MDAxIDE0LjM5ODQgNS4zMTM1NiAxNC4zOTg0IDQuOTYwMVYyLjI0MDFDMTQuMzk4NCAxLjg4NjY0IDE0LjExMTkgMS42MDAxIDEzLjc1ODQgMS42MDAxWiIgZmlsbD0iI2ZmZiIvPgo8cGF0aCBkPSJNNCAxMkwxMiA0TDQgMTJaIiBmaWxsPSIjZmZmIi8%2BCjxwYXRoIGQ9Ik00IDEyTDEyIDQiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSIxLjUiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPgo8L3N2Zz4K&logoColor=ffffff)](https://zread.ai/z-chu/store_scope)

# store_scope

给 Flutter 用的 Jetpack 风格 ViewModel。ViewModel 跟着页面创建、跟着页面释放；需要在页面之间共享的东西，可以活得和整个 App 一样久。不需要代码生成，也没有全局单例。

store_scope 只管两件事：对象什么时候创建、什么时候释放（生命周期），以及对象之间怎么拿到彼此（依赖注入）。界面怎么跟着数据刷新，它不管：可以用 Flutter 自带的 `ValueNotifier`，也可以用 signals、bloc。

> English: [README.md](README.md)

同一个仓库里还有两个配套包。它们不依赖 store_scope，需要时再加：

- [listenable_kit](https://pub.dev/packages/listenable_kit)：计算值、多源 builder，以及页面不在屏幕上时自动停止监听。
- [ui_state_kit](https://pub.dev/packages/ui_state_kit)：用一个类型表示网络请求的加载中、成功、失败，并处理请求之间的竞态。

三个包怎么配合，见[仓库首页的快速上手](https://github.com/z-chu/store_scope/blob/main/README.zh-CN.md)。

## 安装

```yaml
dependencies:
  store_scope: ^0.4.2
```

## 快速上手

下面写一个计数器页面：打开页面时创建 ViewModel，离开页面时释放。

### 1. 在 App 最外层包一个 `StoreScope`

```dart
void main() => runApp(const StoreScope(child: MyApp()));
```

`StoreScope` 持有一个 `Store`，创建出来的实例都存放在这里。整个 App 包一次就够了。

### 2. 写一个 ViewModel

ViewModel 是继承 `ViewModel` 的普通 Dart 类，页面要用的状态放在它的字段里。这里用 Flutter 自带的 `ValueNotifier`：

```dart
class CounterVm extends ViewModel {
  final count = ValueNotifier(0);

  @override
  void init() {
    super.init();
    // 初始化工作放这里：读参数、发起第一个请求。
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

`init()` 在创建之后执行一次，`dispose()` 在释放时执行一次。这两个方法都由 store_scope 调用，你不需要自己调。

### 3. 定义 provider

provider 描述怎么创建这个 ViewModel，一般写成顶层的 `final`：

```dart
final counterProvider = ViewModelProvider((space) => CounterVm());
```

### 4. 在页面里取出来用

页面混入 `ScopedStatelessMixin`，把 `build` 换成 `buildScoped`，就能拿到一个 `StoreSpace`，再用 `space.bind` 取出 ViewModel：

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

运行时发生的事：

1. `CounterPage` 第一次 build 时，`space.bind(counterProvider)` 创建 `CounterVm`，并调用它的 `init()`。
2. 之后每次 build 再调用 `space.bind`，拿到的都是同一个实例。
3. `CounterPage` 离开 widget 树时，store_scope 调用 `CounterVm.dispose()`，`count` 被释放。你不需要在 `State` 里写 `dispose()`。

如果两个页面 bind 了同一个 provider，它们拿到的是同一个实例，等两个页面都离开以后才释放。

## 实例活多久，在定义 provider 时决定

实例活多久，写在定义 provider 的那一行，取用的地方不用再选。

```dart
// 跟着页面：最后一个 bind 它的页面离开时释放
final counterProvider = ViewModelProvider((space) => CounterVm());

// 跟着 App：第一次取用时创建，一直活到 StoreScope 被移除
final cartProvider = ViewModelProvider.shared((space) => CartVm());
```

跟着 App 的实例用 `share` 取，不需要页面的作用域：

```dart
final cart = context.share(cartProvider);
```

`share` 只接受用 `.shared` 定义的 provider，把跟着页面的 provider 传给它会直接编译报错。所以不会出现「本该跟着页面释放的实例，被当成全局的取走了」这种情况。

不是 ViewModel 的普通对象，用 `Provider` 定义。它没有 `init()` 和 `dispose()`，需要清理时传一个 `disposer`：

```dart
// 跟着页面
final databaseProvider = Provider.from(
  (space) => Database(),
  disposer: (db) => db.close(),
);

// 跟着 App
final shopApiProvider = Provider.shared((space) => ShopApi());
```

| 活多久 | 定义 | 取用 |
|---|---|---|
| 跟着页面 | `ViewModelProvider(...)` / `Provider.from(...)` | `space.bind(p)` |
| 跟着一段流程（跨好几个页面） | `ViewModelProvider(...)` / `Provider.from(...)` | `store.bindWith(p, scope)`：`scope` 是你自己持有的 `DisposeStateNotifier`，流程结束时调用它的 `dispose()` |
| 跟着 App | `ViewModelProvider.shared(...)` / `Provider.shared(...)` | `context.share(p)` / `space.share(p)` |

关于 `bind` 还有两点：

- **同一个页面里重复 bind 同一个 provider 没有副作用**，不会多算一次引用，所以直接写在 `build` 里就行。
- **返回值可以不接。** 只想让某个实例跟着当前页面活、暂时不用它时，写 `space.bind(analyticsProvider);` 就行，分析器不会报警告。但不要写成 `late final x = space.bind(p);`：`late` 字段没人读就不会执行，等于没有 bind。

## 带参数的 provider

详情页要按商品 id 区分实例时，用 `withArgument`：

```dart
final productDetailProvider = ViewModelProvider.withArgument(
  (space, String id) => ProductDetailVm(id),
);

final vm = space.bind(productDetailProvider('42'));
```

参数相等就是同一个实例：`productDetailProvider('42')` 不管在哪里 bind，拿到的都是同一个；`productDetailProvider('7')` 是另一个。参数按值比较，`List`、`Map`、`Set` 也按内容比较。最多支持 6 个参数（`withArgument` 到 `withArgument6`）。

想让每个参数对应的实例跟着 App 活，在定义时加 `.asShared`，然后用 `share` 取：

```dart
final userProvider = Provider.withArgument(
  (space, int id) => User(id),
).asShared;

final user = context.share(userProvider(42));
```

一个 provider 要么跟着页面，要么跟着 App，在定义时就定下来，取用的地方不能混用。

## ViewModel 的 `init()` 和 `dispose()`

一个更完整的例子：打开页面时订阅数据、开始定时刷新，离开页面时全部停掉。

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

在 `init()` 里开始的东西，都在 `dispose()` 里停掉，`dispose()` 的最后调用 `super.dispose()`。

如果某个资源是在 `init()` 之后才创建的，比如中途重新开始的轮询，也可以用 `addCloseable`、`addSubscription` 或 `addKeyedCloseable` 把清理方法交给 ViewModel，它们会在同一个 `dispose()` 里执行。

## provider 之间的依赖

provider 的创建函数会收到一个 `StoreSpace`，可以在里面 bind 别的 provider：

```dart
final repositoryProvider = Provider.from((space) => Repository());

final profileProvider = ViewModelProvider((space) {
  final repository = space.bind(repositoryProvider);
  return ProfileVm(repository);
});
```

这里 bind 到的 `Repository` 挂在 `ProfileVm` 身上，而不是挂在页面上。`ProfileVm` 释放时，`Repository` 也跟着释放（前提是没有别的地方还 bind 着它）。

释放的顺序是由内往外：`Repository` 会在 `ProfileVm.dispose()` **之前**释放。所以不要在 `ProfileVm.dispose()` 里再去用 `repository`。

跟着 App 的依赖用 `space.share` 取，它不会跟着 `ProfileVm` 释放。

## 在 widget 里拿到 `StoreSpace`

按你要写的 widget 选一种：

```dart
// StatelessWidget：混入 ScopedStatelessMixin，实现 buildScoped
class CounterPage extends StatelessWidget with ScopedStatelessMixin {
  const CounterPage({super.key});

  @override
  Widget buildScoped(BuildContext context, StoreSpace space) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  }
}

// StatefulWidget：State 混入 ScopedStateMixin，直接用 space
class _CounterPageState extends State<CounterPage> with ScopedStateMixin {
  @override
  Widget build(BuildContext context) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  }
}

// 不想新建一个类：用 ScopedBuilder
ScopedBuilder(
  builder: (context, space, child) {
    final vm = space.bind(counterProvider);
    return CounterView(vm: vm);
  },
)
```

需要的是一个 `Listenable` 形式的作用域时，比如调用 `context.store.bindWith(p, scope)`，用 `space.scope`。`ScopedStateMixin` 也直接提供了 `scope`。

**`AutoStoreWidget`** 自己持有一个新的 `Store`，适合一个独立的页面或流程。在它里面 `share` 出来的实例，活得和这个页面一样久：

```dart
class CheckoutPage extends AutoStoreWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.share(checkoutProvider); // 离开这个页面时释放
    return CheckoutView(vm: vm);
  }
}
```

需要 `State` 时，用 `AutoStoreStatefulWidget`。

## 搭配其他响应式库

store_scope 不关心 ViewModel 里用什么响应式类型。写法都一样：放进 ViewModel，在 `dispose()` 里释放，页面用那个库自己的 builder。

**signals**（[signals](https://pub.dev/packages/signals)）：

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

**flutter_bloc**：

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

## 测试

### 把依赖换成假的

用 `overrides` 把某个 provider 换成假的实现，业务代码不用改。widget 测试用 `StoreScope(overrides: ...)`，纯 Dart 测试用 `StoreImpl(overrides: ...)`：

```dart
final repositoryProvider = Provider.shared<Repository>(
  (space) => RealRepository(),
);

testWidgets('显示假数据', (tester) async {
  await tester.pumpWidget(
    StoreScope(
      overrides: [repositoryProvider.overrideWithValue(FakeRepository())],
      child: const MyApp(),
    ),
  );
  // ...
});

test('纯 Dart', () {
  final store = StoreImpl(
    overrides: [repositoryProvider.overrideWithValue(FakeRepository())],
  );
  expect(store.share(repositoryProvider), isA<FakeRepository>());
});
```

有两种替换方式：

- `overrideWithValue(fake)`：直接给一个现成的实例，大多数情况用这个。
- `overrideWith((space) => fake, dispose: ...)`：给一个创建函数。假的实现自己也要 bind 或 share 别的依赖时用它，因为只有在创建函数里才拿得到 `StoreSpace`。

### 想测 ViewModel 本身，就只替换它的依赖

替换 ViewModel 的依赖，ViewModel 用真的。这样它的 `init()`、`dispose()` 都和线上一样执行：

```dart
final repoProvider = Provider.shared<Repo>((space) => HttpRepo());

final userVmProvider = ViewModelProvider(
  (space) => UserVm(space.share(repoProvider)),
);

// 只换掉 Repo，UserVm 还是真的
StoreScope(
  overrides: [repoProvider.overrideWithValue(FakeRepo())],
  child: const MyApp(),
);
```

### 替换掉的 ViewModel，store_scope 不会调用它的 `init()` 和 `dispose()`

如果把整个 ViewModel 换成假的，store_scope 只负责在需要它的地方把它交出去，不会调用它的 `init()` 和 `dispose()`。这是故意的：假的实例常常在测试开头创建一次，被好几个用例共用；如果 store_scope 帮你 dispose 了它，下一个用例拿到的就是一个已经释放的对象，报错的位置会离真正的原因很远。谁创建的实例，谁负责它的生命周期。

需要执行这两个方法时，自己调。假的实现不需要 `StoreSpace` 时，在注入之前调：

```dart
final fake = FakeUserVm();
fake.init();               // init() 里有初始状态时调用
addTearDown(fake.dispose); // 需要清理时调用

StoreScope(
  overrides: [userVmProvider.overrideWithValue(fake)],
  child: const MyApp(),
);
```

假的实现在 `init()` 里要 bind 依赖时，它需要一个 `StoreSpace`，就把这两个调用写进 `overrideWith`：

```dart
StoreScope(
  overrides: [
    userVmProvider.overrideWith(
      (space) => FakeUserVm(space)..init(),
      dispose: (vm) => vm.dispose(), // Store 释放实例时执行
    ),
  ],
  child: const MyApp(),
);
```

这种写法要在创建函数里**新建**实例，不要返回外面已经创建好的那一个：创建函数可能会被调用不止一次，那样 `init()` 就执行了两遍。

另外两点：

- 带参数的 provider 按参数值替换：`userProvider(42).overrideWithValue(...)` 只替换 `userProvider(42)`，`userProvider(7)` 还是真的。
- `overrides` 只在创建 `Store` 时读取一次。运行中想换，要给 `StoreScope` 一个新的 `key`（或新的 `storeOwner`），让它重建 `Store`。

## 生命周期规则汇总

- 跟着页面的实例按「有几个作用域 bind 了它」计数，最后一个作用域消失时才释放。
- 跟着 App 的实例（`.shared`）不挂在任何页面上，一直活到 `StoreScope` 被移除。
- 移除 `StoreScope` 时，它的 `Store` 里所有实例都会被释放，跟着页面的和跟着 App 的都一样。
- ViewModel 释放时执行 `dispose()`，用 `addCloseable`、`addSubscription`、`addKeyedCloseable` 登记的清理也在这时执行。
- 作用域消失引起的释放是由内往外的：一个实例 bind 的依赖，会在它自己的 `dispose()` 之前释放。移除 `StoreScope` 时则按创建顺序逐个释放，不做这种级联。这两种情况下都不要依赖释放的先后顺序。
- 用 `overrides` 注入的实例不受上面这些规则管理：store_scope 不会调用它的 `init()` 和 `dispose()`。

## 和其他方案的区别

Riverpod 把依赖注入和响应式绑在一起，官方推荐用代码生成；get_it 是全局注册表，实例不会跟着页面释放；GetX 也是全局注册表，controller 什么时候删除取决于路由和 Bindings 的配置；provider 按类型查找，没有 ViewModel 式的 `init()` / `dispose()`。store_scope 只做作用域生命周期和依赖注入，状态用什么响应式类型由你决定。逐项对比见[与替代方案对比](https://github.com/z-chu/store_scope/blob/main/docs/comparison.zh-CN.md)。

## API 速查

| | |
|---|---|
| `StoreScope({child, overrides, storeOwner})` | 给子树持有一个 `Store` |
| `ViewModelProvider((space) => vm)` | 跟着页面的 ViewModel（另有 `.shared`、`.withArgument*`、`.asShared`） |
| `Provider.from((space) => x, disposer: ...)` | 跟着页面的普通对象 |
| `Provider.shared((space) => x, disposer: ...)` | 跟着 App 的普通对象 |
| `Provider.withArgument(...)` | 带参数的 provider（`…2` 到 `…6`） |
| `.asShared` | 让带参数的 provider 跟着 App |
| `space.bind(p)` | 取跟着当前作用域的实例 |
| `store.bindWith(p, listenable)` | 取跟着任意 `Listenable` 的实例 |
| `context.share(p)` / `space.share(p)` / `store.share(p)` | 取跟着 App 的实例 |
| `p.overrideWithValue(v)` / `p.overrideWith(...)` | 测试时替换 |
| `ScopedStatelessMixin` / `ScopedStateMixin` / `ScopedBuilder` | 在 widget 里拿到 `StoreSpace` |
| `AutoStoreWidget` / `AutoStoreStatefulWidget` | 自己持有一个 `Store` 的 widget |
| `DisposeStateNotifier` | 可以当作自定义作用域的 `Listenable` |
| `context.store` / `context.storeOrNull` / `context.storeMounted` | 读取最近的 `Store` |

## 示例

能直接运行的示例在 [`example/`](example)。覆盖全部功能的真机集成测试在 [`example/integration_test/`](example/integration_test)，运行：

```bash
cd example && flutter test integration_test -d <device-id>
```

## 参与贡献

欢迎提 issue 和 PR。本包没有代码生成，运行时只依赖 Flutter 和 `equatable`。`flutter test` 跑单元测试，在 `example/` 下运行 `flutter test integration_test` 跑真机测试。

## 了解更多

- 交互式文档与问答：<https://zread.ai/z-chu/store_scope>
- [License：MIT](LICENSE)
