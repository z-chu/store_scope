# listenable_kit

[![pub package](https://img.shields.io/pub/v/listenable_kit.svg)](https://pub.dev/packages/listenable_kit)

给 Flutter 的 `ValueNotifier` / `ValueListenable` 用的一组工具：多源 builder、惰性计算值、可监听的 `List`。另外还有**按可见性门控**：页面不在屏幕上时，widget 会停止监听，类似 LiveData 只给活跃的观察者发数据。

- 判断「被别的页面盖住」用的是 Flutter 自己的 `TickerMode`，不需要注册路由观察者。
- 适用于任何容器：`IndexedStack`、`TabBarView`、`PageView`，或者你自己写的容器。
- 除了 Flutter 没有其他依赖。

它属于 [store_scope](https://github.com/z-chu/store_scope) 这一组包，但不依赖 store_scope。

> English: [README.md](README.md)

```yaml
dependencies:
  listenable_kit: ^0.1.2
```

需要 Flutter 3.41 或更高版本。

## 一个例子

```dart
// ViewModel 对外只暴露普通的 ValueListenable
class PortfolioViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});

  // 惰性：只有在有人监听时才计算
  late final rows = ComputedNotifier2(
    source1: positions,
    source2: prices,
    compute: buildRows,
  );
}

// 每个 tab 标明自己什么时候在屏上。
// tab 是 State 里的 ValueNotifier<int>，切换时在 setState 里改它的值。
IndexedStack(
  index: tab.value,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tab, child: PortfolioPage()),
    VisibilityScope.indexed(index: 1, currentIndex: tab, child: MarketsPage()),
  ],
)

// 页面用 GatedValueListenableBuilder 监听，它会跟随最近的 VisibilityScope。
// 参数和 Flutter 自带的 ValueListenableBuilder 一样。
GatedValueListenableBuilder<List<HoldingRow>>(
  valueListenable: vm.rows,
  builder: (context, rows, child) {
    return RowList(rows);
  },
)
```

当持仓 tab 看不见时（选了别的 tab、上面盖了一个页面、或者 App 在后台），builder 会停止监听 `rows`。`rows` 没有监听者了，它也就不再监听 `positions` 和 `prices`，`buildRows` 一次都不会执行。tab 回到屏幕上时，builder 用当前的值重建一次。

## 可见性

### `VisibilityScope`

有些容器会让几个页面同时留在 widget 树里，但一次只显示一个。给这种容器的每个子页面包一层 `VisibilityScope`。子树里的任何地方都能通过 `VisibilityScope.of(context)` 读到它，本包里带门控的 builder 会自动去读。

一个子树在同时满足下面几条时算**可见**：

- 外层所有的 `VisibilityScope` 都可见（可以嵌套）；
- 它被选中了。选中是由你告诉 scope 的，因为只有你知道自己的容器怎么切换；
- 没有被不透明的路由盖住；
- App 在前台（见 [`AppForeground`](#appforeground)）。

**IndexedStack / 底部导航**

```dart
class _MainPageState extends State<MainPage> {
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
          VisibilityScope.indexed(index: 0, currentIndex: tab, child: const HomePage()),
          VisibilityScope.indexed(index: 1, currentIndex: tab, child: const SearchPage()),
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
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '首页'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: '搜索'),
        ],
      ),
    );
  }
}
```

`IndexedStack` 不会关掉没选中的子页面的 `TickerMode`，所以必须用 `VisibilityScope.indexed` 告诉 scope 哪个 tab 被选中了。

**TabBarView**

```dart
// 在持有 TabController 的 State 里：
final tabIndex = ValueNotifier(0);

@override
void initState() {
  super.initState();
  controller.addListener(() => tabIndex.value = controller.index);
}

TabBarView(
  controller: controller,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: tabIndex, child: const NewsTab()),
    VisibilityScope.indexed(index: 1, currentIndex: tabIndex, child: const VideoTab()),
  ],
)
```

**PageView**

```dart
final page = ValueNotifier(0);

PageView(
  onPageChanged: (i) => page.value = i,
  children: [
    VisibilityScope.indexed(index: 0, currentIndex: page, child: const IntroPage()),
    VisibilityScope.indexed(index: 1, currentIndex: page, child: const DetailsPage()),
  ],
)
```

如果你的容器不是按下标切换的，就直接传一个 `ValueListenable<bool>`：`VisibilityScope(selected: isExpanded, child: …)`。无论哪种写法，传进去的 listenable 在 scope 的整个生命周期里都必须是同一个实例，不要在 `build` 里新建。

**为什么不需要注册任何东西。** 当一个路由被不透明的路由完全盖住时，Flutter 的 `Overlay` 会把它的 `TickerMode` 关掉，看不见的页面就是这样停掉动画的。`VisibilityScope` 读的就是这个信号，所以嵌套的 Navigator、各种路由库都能用，不需要 `NavigatorObserver`。dialog 和 bottom sheet 不是不透明的，后面的页面仍然算可见。push 一个新页面时，要等转场动画结束才算盖住；pop 时，下面的页面从第一帧起就恢复可见。

有一个副作用：其他会关掉 `TickerMode` 的东西，也会让子树变成不可见，比如 `CupertinoTabScaffold` 里没选中的 tab，或者 `Visibility(visible: false, maintainState: true)`。如果想让这样的子树仍然算可见，就给里面带门控的 builder 传 `visible:`。

不在任何 scope 里时，`VisibilityScope.of` 返回 `VisibilityScope.alwaysVisible`，builder 的表现就和普通 builder 一样。

### `AppForeground`

`AppForeground.instance` 是一个 `ValueListenable<bool>`，App 在前台时为 true。在哪里都能用，不需要 `BuildContext`。只有 App 被切到后台或即将退出（`paused` / `detached`）时才算离开前台；来电、系统弹窗这类短暂的打断（`inactive` / `hidden`）不算，免得长连接被反复断开重连。

每个 `VisibilityScope` 都会考虑它。不想考虑的话，给 scope 传 `useAppForeground: false`。

## Builder

一共两套，区别只在门控：

| | 不带门控（一直监听） | 带门控（看不见时停止监听） |
|---|---|---|
| 1 个 listenable | Flutter 自带的 `ValueListenableBuilder` | `GatedValueListenableBuilder` |
| 2 到 10 个 | `ValueListenableBuilder2` … `ValueListenableBuilder10` | `GatedValueListenableBuilder2` … `GatedValueListenableBuilder10` |

名字里有 `Gated` 的才带门控。同一行的两个组件参数一样，带门控的只多一个可选的 `visible:`，从左边换到右边只改类名。

### 多个 listenable：`ValueListenableBuilder2` … `ValueListenableBuilder10`

Flutter 自带的 `ValueListenableBuilder` 只能监听一个。这几个可以同时监听 2 到 10 个，任何一个变了就重建。它们和 Flutter 自带的一样，不带门控：

```dart
ValueListenableBuilder2<User, Settings>(
  source1: vm.user,
  source2: vm.settings,
  builder: (context, user, settings, child) {
    return ProfileHeader(user, settings);
  },
)
```

### 带门控：`GatedValueListenableBuilder`、`GatedValueListenableBuilder2` … `10`

页面不在屏幕上时停止监听。从不带门控的版本换过来，只改类名：

```dart
// 1 个：参数和 Flutter 自带的 ValueListenableBuilder 一样
GatedValueListenableBuilder<int>(
  valueListenable: vm.counter,
  builder: (context, count, child) {
    return Text('$count');
  },
)

// 2 个：参数和 ValueListenableBuilder2 一样
GatedValueListenableBuilder2<User, Settings>(
  source1: vm.user,
  source2: vm.settings,
  builder: (context, user, settings, child) {
    return ProfileHeader(user, settings);
  },
)
```

### 简写（可跳过）

带门控的组件都有更短的写法，效果完全一样，回调里只拿到值、没有 `context` 和 `child`。不熟悉的话，直接用上面的组件就行。

```dart
// 等价于 GatedValueListenableBuilder
vm.counter.build((count) => Text('$count'))

// 等价于 GatedValueListenableBuilder2：把几个 listenable 放进一个 record
(vm.user, vm.settings).build((user, settings) => ProfileHeader(user, settings))
```

### 门控做什么、不做什么

带门控的 builder（名字里有 `Gated` 的，以及它们的简写）都会跟随最近的 `VisibilityScope`：

- **不可见时**，停止监听数据源，也不重建。屏幕上保持最后显示的值。
- **重新可见时**，用数据源当前的值重建一次，不回放中间发生过的变化。就算期间什么都没变，也会重建这一次，因为它没在监听，无法知道有没有变。

门控只拦**下游**，不会暂停数据源本身：定时器、WebSocket、轮询都照常运行。停下来的只是那些「因为有人监听才发生」的工作，比如一串 `ComputedNotifier`。详见 [ViewModel 和可见性](#viewmodel-和可见性)。

传 `visible:` 可以换成别的门；传 `VisibilityScope.alwaysVisible` 可以让某一个 builder 不受门控：

```dart
GatedValueListenableBuilder<int>(
  valueListenable: vm.unreadCount,
  visible: VisibilityScope.alwaysVisible,
  builder: (context, n, child) {
    return Badge.count(count: n);
  },
)
```

Flutter 自带的 `ValueListenableBuilder` 和本包的 `ValueListenableBuilder2` … `10` 都不带门控，不管页面在不在屏上都一直监听。

### `GatedStreamBuilder`

带同样门控的 `StreamBuilder`，区别只有一点：不可见时它**不会取消订阅**。它继续接收新值，只是不重建；重新可见时，如果期间收到过新值，就重建一次。取消一个流的订阅可能会一路传到上游（比如取消 WebSocket 订阅），导致丢数据，所以它只拦重建。

```dart
GatedStreamBuilder<Quote>(
  stream: quotes,
  initialData: Quote.empty,
  builder: (context, quote) => QuoteRow(quote),
)
```

### `GatedNotifier`

给不经过 builder 的代码用的同一套门控：

```dart
final shown = vm.rows.gatedBy(VisibilityScope.of(context));
```

门关着时，它停止监听数据源，保持最后的值；门打开时，用数据源当前的值通知一次。

## 计算值

`ComputedNotifier` 从一个 listenable 计算出新值，`ComputedNotifier2` … `ComputedNotifier10` 从多个计算：

```dart
final total = ComputedNotifier2<double, List<Item>, double>(
  source1: cart,
  source2: taxRate,
  compute: (items, rate) => subtotal(items) * (1 + rate),
);
```

**简写：** 在 listenable 上，或者在几个 listenable 组成的 record 上调用 `.computed`：

```dart
final doubled = counter.computed((n) => n * 2);
final total = (cart, taxRate).computed((items, rate) => subtotal(items) * (1 + rate));
```

- **惰性。** 只有自己有监听者时，它才去监听数据源。没有监听者时读取 `value`，就直接用数据源当前的值计算。
- **去重。** 只有结果变化（`!=`）时才通知。如果 `compute` 每次都返回一个新集合，传 `updateShouldNotify: (a, b) => !listEquals(a, b)`，按内容比较。
- **把数据源的值当成不可变的。** 要换就整个换掉，不要原地修改。没有监听者时，它通过比较数据源的值和上次用的值来判断要不要重新计算；原地修改过的对象仍然等于它自己，就会返回旧的结果。所以 `ListNotifier` 不适合做它的数据源。
- 连续修改两个数据源会通知两次，第一次拿到的是「新的数据源 1 × 旧的数据源 2」。界面上察觉不到（两次通知落在同一帧），但不要把发请求这类副作用直接挂在多源计算值上。

## `ListNotifier`

一个同时也是 `ValueListenable` 的 `List`。可以原地修改（`add`、`sort`、`removeWhere`），每次修改只通知一次，批量修改也一样：

```dart
final rows = ListNotifier<HoldingRow>();
rows.update((list) {
  list[3] = updated;
  list.sort(byPrice);
}); // 只通知一次
```

适合数据量大、经常小改动的列表，这种情况下每次都复制整个列表很浪费。如果需要比较新旧值、做计算值，或者要把列表交给异步代码，就用不可变的 `ValueNotifier<List<T>>`。具体的取舍写在类的文档注释里。

## `.listen`

```dart
final subscription = vm.selected.listen((item) => analytics.log(item));
// 之后
subscription.cancel(); // 调用两次也没问题
```

回调拿到的是新值；订阅时不会用当前值调用一次。注意它不受门控，见下一节。

## ViewModel 和可见性

ViewModel 应该只暴露普通的 `ValueListenable`，不需要知道页面在不在屏上。门控放在监听的地方。

### 派生值：写成 `ComputedNotifier`

把所有派生值都写成 `ComputedNotifier`，再用带门控的 builder 监听。页面看不见时 builder 停止监听，计算值失去最后一个监听者，整条计算链就停下来了，不需要写任何代码。

如果在 ViewModel 里用 `.listen()` 或 `addListener` 监听，不管有没有人看结果，这条链都会一直运行。

**之前：** 页面告诉 ViewModel 自己可不可见，ViewModel 手动连好所有东西：

```dart
class HoldingsViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});
  final rows = ValueNotifier<List<HoldingRow>>([]);
  bool _visible = true;

  HoldingsViewModel() {
    positions.addListener(_rebuildRows);
    prices.addListener(_rebuildRows);
  }

  void setPageVisible(bool visible) {
    _visible = visible;
    if (visible) _rebuildRows();
  }

  void _rebuildRows() {
    if (!_visible) return;
    rows.value = buildRows(positions.value, prices.value);
  }
}
```

**之后：** 一个计算值，页面只管监听：

```dart
class HoldingsViewModel {
  final positions = ValueNotifier<List<Position>>([]);
  final prices = ValueNotifier<Map<String, double>>({});
  late final rows = ComputedNotifier2(
    source1: positions,
    source2: prices,
    compute: buildRows,
  );
}

// 页面上：
GatedValueListenableBuilder<List<HoldingRow>>(
  valueListenable: vm.rows,
  builder: (context, rows, child) {
    return RowList(rows);
  },
)
```

### 数据源：轮询和长连接

门控不会停掉数据源，要不要停需要你单独决定：

1. **优先跟着 App 前后台走**，而不是跟着页面。App 在后台时停止轮询、断开连接，用 `AppForeground.instance`：

   ```dart
   AppForeground.instance.listen((foreground) {
     foreground ? socket.connect() : socket.disconnect();
   });
   ```

2. **页面看不见时要停掉某个数据源之前，先确认还有没有别人在用它的数据。** 一个共享的 repository 可能还在给别的页面供数据，或者某个决策依赖它保持最新。

3. **如果确实要跟着页面停**，就让页面把自己的可见性交给 ViewModel：

   ```dart
   class QuoteViewModel {
     Timer? _timer;
     ValueSubscription? _visibility;

     void bindVisibility(ValueListenable<bool> visible) {
       _visibility?.cancel();
       _visibility = visible.listen(_poll);
       _poll(visible.value);
     }

     void _poll(bool visible) {
       _timer?.cancel();
       _timer = visible ? Timer.periodic(const Duration(seconds: 5), (_) => refresh()) : null;
     }

     void dispose() {
       _visibility?.cancel();
       _timer?.cancel();
     }
   }

   // 页面的 State 里：
   @override
   void didChangeDependencies() {
     super.didChangeDependencies();
     vm.bindVisibility(VisibilityScope.of(context));
   }
   ```

## 已经在用 `lifecycle` 包？

[lifecycle](https://pub.dev/packages/lifecycle) 的 `LifecycleController` 本身就是一个 `ValueListenable<LifecycleSnapshot>`，转成门只需要一行：

```dart
final visible = LifecycleScope.of(context).computed((s) => s.visible);

// 作为下面整个子树的 scope：
VisibilityScope(selected: visible, child: …)

// 或者只给一个 builder 用：
GatedValueListenableBuilder<List<HoldingRow>>(
  valueListenable: vm.rows,
  visible: visible,
  builder: (context, rows, child) {
    return RowList(rows);
  },
)
```

`visible` 只创建一次（放在 `State` 里），不要在 `build` 里创建。

## License

[MIT](LICENSE)
