# ui_state_kit

[![pub package](https://img.shields.io/pub/v/ui_state_kit.svg)](https://pub.dev/packages/ui_state_kit)

用一个类型 `UiState` 表示一次异步请求的状态：还没开始、加载中、成功、失败。刷新和失败时可以带着上一次的结果，页面不会闪成空白。另外提供 `UiStateNotifier`，把发请求、设状态、处理竞态这几件事包在一起，以及两种分页控制器。

只依赖 Flutter。

> English: [README.md](README.md)

```yaml
dependencies:
  ui_state_kit: ^0.1.0
```

## 目录

1. [四种状态](#1-四种状态)
2. [手动设置状态](#2-手动设置状态)
3. [带上上次的结果](#3-带上上次的结果)
4. [在页面上显示](#4-在页面上显示)
5. [用 UiStateNotifier 省掉样板代码](#5-用-uistatenotifier-省掉样板代码)
6. [取消、推送和重置](#6-取消推送和重置)
7. [App 启动时的设置](#7-app-启动时的设置)
8. [转换和其他小工具](#8-转换和其他小工具)
9. [分页](#9-分页)
10. [UiData](#10-uidata)
11. [判等规则](#11-判等规则)
12. [API 速查](#12-api-速查)

## 1. 四种状态

一次请求总是处在下面某一种状态：

| 状态 | 含义 | 带着什么 |
|---|---|---|
| `UiInitial()` | 还没发起请求 | 什么都不带 |
| `UiLoading()` | 请求进行中 | 可以带上次的数据 `fallback`、取消方法 `canceler` |
| `UiSuccess(value)` | 请求成功 | 数据 `value` |
| `UiFailure(error)` | 请求失败 | 错误 `error`、`stackTrace`、重试方法 `retry`、上次的数据 `fallback` |

这四个类合起来是 `UiState<T>`，`T` 是数据的类型。`T` 请用非空类型；「没有数据」用空列表或者专门的空对象表示。

## 2. 手动设置状态

`UiState` 放进一个普通的 `ValueNotifier` 就能用。发请求时按顺序设置：先设为加载中，成功就设为成功，抛了异常就设为失败。

```dart
final fruits = ValueNotifier<UiState<List<String>>>(const UiInitial());

Future<void> load() async {
  fruits.value = const UiLoading();
  try {
    final list = await api.fetchFruits();
    fruits.value = UiSuccess(list);
  } catch (error, stackTrace) {
    fruits.value = UiFailure(error, stackTrace: stackTrace, retry: load);
  }
}
```

`retry: load` 把「怎么重试」放进了失败状态里，页面上的重试按钮直接调用它就行，不需要知道数据是从哪来的。

## 3. 带上上次的结果

刷新列表时，如果先把状态设成一个空的 `UiLoading()`，页面会先变成转圈，旧列表消失，等新数据回来再出现，看起来像闪了一下。刷新失败时也一样，旧列表没了，只剩一个错误提示。

`UiLoading` 和 `UiFailure` 都可以带一个 `fallback`，也就是上一次成功拿到的数据：

```dart
Future<void> refresh() async {
  final old = fruits.value.valueOrFallback; // 现在屏幕上的数据，没有就是 null

  fruits.value = UiLoading(fallback: old);
  try {
    final list = await api.fetchFruits();
    fruits.value = UiSuccess(list);
  } catch (error, stackTrace) {
    fruits.value = UiFailure(
      error,
      stackTrace: stackTrace,
      retry: refresh,
      fallback: old,
    );
  }
}
```

读的时候用下面几个属性，它们在四种状态上都能用：

| 属性 | 含义 |
|---|---|
| `hasValue` | 有没有可以显示的数据：成功的 `value`，或者加载中、失败时带着的 `fallback` |
| `valueOrFallback` | 可以显示的数据；没有就是 `null` |
| `requireValue` | 可以显示的数据；没有就抛 `StateError`。和 `hasValue` 的判断一致，所以 `if (state.hasValue) state.requireValue` 一定不会抛 |
| `isRefreshing` | 是不是「带着旧数据的加载中」 |
| `value` | 只有 `UiSuccess` 才有，其他状态是 `null` |
| `fallback` | 只有 `UiLoading` 和 `UiFailure` 才可能有 |

判断有没有数据，请用 `hasValue`，不要用 `value != null`：后者在加载中和失败时总是 `null`，而且对 `UiState<void>` 不成立。

## 4. 在页面上显示

`ValueNotifier` 用 Flutter 自带的 `ValueListenableBuilder` 监听。最直接的写法是用 `if` 一个个判断：

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: fruits,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const CircularProgressIndicator();
    }
    if (state is UiFailure<List<String>>) {
      return TextButton(onPressed: state.retry, child: const Text('重试'));
    }
    if (state.isSuccess) {
      return FruitList(state.value!);
    }
    return const SizedBox(); // 还没开始
  },
)
```

**带上次结果的版本**：只要有数据就先显示数据，再根据状态加一个小进度条或者错误提示：

```dart
builder: (context, state, child) {
  if (!state.hasValue) {
    // 第一次加载，还没有任何数据
    if (state is UiFailure<List<String>>) {
      return TextButton(onPressed: state.retry, child: const Text('重试'));
    }
    return const CircularProgressIndicator();
  }

  return Column(
    children: [
      if (state.isRefreshing) const LinearProgressIndicator(),
      if (state is UiFailure<List<String>>)
        Text('刷新失败：${state.error}'),
      Expanded(child: FruitList(state.requireValue)),
    ],
  );
}
```

**用 `switch`**：`UiState` 是 sealed class，用 `switch` 表达式时，漏写了哪种状态编译器会报错：

```dart
builder: (context, state, child) => switch (state) {
  UiInitial() => const SizedBox(),
  UiLoading() => const CircularProgressIndicator(),
  UiSuccess(:final value) => FruitList(value),
  UiFailure(:final error, :final retry) => TextButton(
    onPressed: retry,
    child: Text('失败：$error，点击重试'),
  ),
}
```

**用 `buildWidget`**：如果你更习惯回调的写法，效果和 `switch` 一样，`onInitial` 不传时显示空白：

```dart
builder: (context, state, child) => state.buildWidget(
  onLoading: (loading) => const CircularProgressIndicator(),
  onSuccess: (success) => FruitList(success.value),
  onFailure: (failure) => TextButton(
    onPressed: failure.retry,
    child: const Text('重试'),
  ),
)
```

这几种写法效果一样，选读起来最顺的那个就行。

## 5. 用 UiStateNotifier 省掉样板代码

第 2、3 节的写法每个请求都要写一遍，而且有一个漏洞：用户连续刷新两次，如果第一次请求比第二次晚回来，旧数据就会盖掉新数据。

`UiStateNotifier` 是一个 `ValueNotifier<UiState<T>>`，它的 `run` 方法做的就是第 3 节那些步骤，并且处理了这个问题：

```dart
final fruits = UiStateNotifier<List<String>>();

void load() {
  fruits.run(() => api.fetchFruits());
}
```

`run` 会：

1. 把状态设为 `UiLoading`，带上当前的数据作为 `fallback`；
2. 调用传进来的函数；
3. 成功就设为 `UiSuccess`；抛了异常就设为 `UiFailure`，带上 `stackTrace`、`fallback`，以及一个调用后会重新执行这次请求的 `retry`；
4. 如果在请求返回之前又调用了 `run`（或者 `push`、`cancel`、`reset`），这次请求的结果直接丢掉。所以先发出的慢请求永远盖不掉后来的数据。

不想保留旧数据时，传 `keepValue: false`：

```dart
fruits.run(() => api.fetchFruits(), keepValue: false);
```

因为它就是一个 `ValueNotifier`，第 4 节里所有的页面写法都照样能用。用完和普通 `ValueNotifier` 一样要调用 `dispose()`；`dispose()` 之后才回来的请求结果会被忽略，不会报错。

**用了 `UiStateNotifier`，就不要再自己写 `fruits.value = …`。** 直接赋值不会作废进行中的请求，请求一回来就会把你设的值盖掉。改状态只用第 6 节的这几个方法。

## 6. 取消、推送和重置

| 方法 | 作用 |
|---|---|
| `run(task)` | 发起一次请求，并取消上一次还在进行的请求 |
| `push(value)` | 直接设为成功并放入新数据，比如 WebSocket 推送过来的；进行中的请求作废 |
| `cancel()` | 取消进行中的请求：有旧数据就回到 `UiSuccess(旧数据)`，没有就回到 `UiInitial`。不在加载中时什么都不做 |
| `reset()` | 不管现在是什么状态，都回到 `UiInitial`；进行中的请求作废。可以用来清掉残留的失败状态 |

**真正取消网络请求。** 「作废」只是丢掉结果，请求本身还在跑。想把它真的停下来，就把取消的方法通过 `onCancel` 交给 `run`。以 dio 的 `CancelToken` 为例：

```dart
CancelToken? token;

fruits.run(
  () {
    token = CancelToken(); // 每次请求新建一个
    return api.fetchFruits(cancelToken: token);
  },
  onCancel: () {
    token?.cancel();
  },
);
```

`retry` 会原样复用 `onCancel`，所以 `CancelToken` 要像上面这样在请求的函数里面新建，每次请求一个。

**从页面上取消。** `run` 设置的 `UiLoading` 自带 `canceler`，页面拿到状态就能取消，不需要知道请求是怎么发的：

```dart
if (state is UiLoading<List<String>>) {
  return TextButton(onPressed: state.cancel, child: const Text('取消'));
}
```

## 7. App 启动时的设置

两个可选的全局钩子，在 `main` 里设置一次：

```dart
void main() {
  // 每次请求失败、进入 UiFailure 时调用，比如记日志或上报
  UiStateNotifier.onErrorObserver = (error, stackTrace) {
    print('请求失败：$error');
  };

  // 哪些错误表示「请求被取消了」。命中的错误不会进入 UiFailure，
  // 状态会回到旧数据或 UiInitial。以 dio 为例：
  UiStateNotifier.cancellationTest = (error) {
    return error is DioException && error.type == DioExceptionType.cancel;
  };

  runApp(const MyApp());
}
```

## 8. 转换和其他小工具

**`mapValue`**：把 `UiState<A>` 转成 `UiState<B>`，状态和它带着的东西（`fallback`、`error`、`retry`、`canceler`）都不变，只转换数据。适合把接口返回的原始数据转成页面要用的样子：

```dart
final UiState<List<String>> names = state.mapValue(
  (users) => users.map((u) => u.name).toList(),
);
```

**`updateIfEmpty`**：只在当前没有可显示的数据时才设置新状态，比如先用缓存垫一下：

```dart
fruits.updateIfEmpty(() => UiSuccess(cachedFruits));
```

它内部是直接给 `value` 赋值的，所以用在 `UiStateNotifier` 上时，请在没有请求进行中的时候调用。

**静态工厂**：`UiState.initial()`、`UiState.loading(...)`、`UiState.success(value)`、`UiState.failure(error, ...)`，返回类型是 `UiState<T>`，和直接用构造函数效果一样。

## 9. 分页

`UiPageNumberController` 按页码分页，页码从 1 开始：

```dart
final pages = UiPageNumberController<String>(
  fetchPage: (page) async {
    final result = await api.fetchFruits(page: page);
    return PageResult(items: result.items, hasMore: result.hasMore);
  },
);

pages.refresh();  // 加载第一页，下拉刷新也用它
pages.loadMore(); // 加载下一页，比如滚动到底部时
```

接口用游标而不是页码时，用 `UiPagedController`，`fetchPage` 收到的游标是 `null` 表示第一页，返回 `CursorPageResult`，`nextCursor` 为 `null` 表示没有更多了：

```dart
final pages = UiPagedController<String, String>(
  fetchPage: (cursor) async {
    final result = await api.fetchFruits(after: cursor);
    return CursorPageResult(items: result.items, nextCursor: result.next);
  },
);
```

两个控制器都提供三个可以监听的字段：

| 字段 | 类型 | 用途 |
|---|---|---|
| `listState` | `UiStateNotifier<List<T>>` | 整个列表：第一次加载、下拉刷新、第一次加载失败、数据 |
| `loadMoreState` | `UiStateNotifier<void>` | 列表底部：`UiInitial` 是空闲，`UiLoading` 显示转圈，`UiFailure` 显示失败和重试按钮 |
| `hasMore` | `ValueNotifier<bool>` | 底部显示「没有更多了」 |

第一次加载失败和加载更多失败分别落在 `listState` 和 `loadMoreState` 上，页面不用自己区分。

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: pages.listState,
  builder: (context, state, child) {
    if (!state.hasValue) {
      if (state is UiFailure<List<String>>) {
        return TextButton(onPressed: state.retry, child: const Text('重试'));
      }
      return const CircularProgressIndicator();
    }
    return ListView(
      children: [for (final item in state.requireValue) Text(item)],
    );
  },
)
```

几点说明：

- 控制器不会自己加载，第一次 `refresh()` 由你调用；用完调用 `dispose()`。
- 刷新进行中时调用 `loadMore()`，不会被丢掉，而是等刷新结束后再加载下一页。用户正停在列表底部，不会再有新的滚动事件来触发它，丢掉的话列表就卡住了。
- 刷新时，进行中的「加载更多」会被作废，回来的旧页不会拼进新列表。

## 10. UiData

`UiData<R, U>` 把原始数据和由它转换出来的界面数据放在一起，点击某一行时还能拿到原始对象：

```dart
final rows = users
    .map((user) => UiData.from(raw: user, transform: (u) => '${u.name}（${u.age}）'))
    .toList();

rows.uiModels; // 列表要显示的文字
rows.raws;     // 原始的 User 对象
```

## 11. 判等规则

`ValueNotifier` 只在新值和旧值不相等时才通知，所以判等规则会影响页面是否重建：

- `UiInitial` 同类型之间都相等。
- `UiLoading` 只比较 `fallback`，`UiFailure` 只比较 `error` 和 `fallback`。回调（`canceler`、`retry`）不参与比较，因为每次都是新的闭包，参与比较的话永远不相等。
- `UiSuccess` 故意没有重写 `==`，只比较是不是同一个对象。数据常常是很大的列表，逐个元素比较的成本比重建一次还高。

## 12. API 速查

| | |
|---|---|
| `UiInitial()` / `UiLoading({fallback, canceler})` / `UiSuccess(value)` / `UiFailure(error, {stackTrace, retry, fallback})` | 四种状态 |
| `isInitial` / `isLoading` / `isSuccess` / `isFailure` | 判断状态 |
| `hasValue` / `valueOrFallback` / `requireValue` / `isRefreshing` | 读取可显示的数据 |
| `value` / `fallback` | 成功的数据 / 带着的旧数据 |
| `mapValue(f)` / `buildWidget(...)` | 转换数据 / 按状态构建 widget |
| `UiLoading.cancel()` | 调用 `canceler` |
| `UiStateNotifier.run(task, {keepValue, onCancel})` | 发请求并自动设置状态 |
| `push(value)` / `cancel()` / `reset()` | 推送新数据 / 取消 / 重置 |
| `UiStateNotifier.onErrorObserver` / `cancellationTest` | 全局钩子 |
| `updateIfEmpty(() => state)` | 没有数据时才设置 |
| `UiPageNumberController` / `UiPagedController` | 页码分页 / 游标分页 |
| `UiData` / `raws` / `uiModels` | 原始数据和界面数据 |

能直接运行的例子在 [`example/`](example) 目录里。

## License

[MIT](LICENSE)
