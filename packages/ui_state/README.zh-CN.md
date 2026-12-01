# ui_state

[![pub package](https://img.shields.io/pub/v/ui_state.svg)](https://pub.dev/packages/ui_state)

一个表示异步请求状态的小包：还没开始、加载中、成功、失败。它还会替你发起请求，并保证先发出的慢请求不会盖掉后来的新数据。

只依赖 Flutter。

> English: [README.md](README.md)

```yaml
dependencies:
  ui_state: ^0.1.0
```

## 四种状态

一次请求总是处在下面某一种状态：

| 状态 | 含义 |
|---|---|
| `UiInitial` | 还没发起请求 |
| `UiLoading` | 请求进行中 |
| `UiSuccess` | 请求成功，数据在 `value` 里 |
| `UiFailure` | 请求失败，错误在 `error` 里 |

这四种状态合起来就是 `UiState<T>` 类型，`T` 是数据的类型。

## 加载一个列表

创建一个 `UiStateNotifier`，调用 `run`，把加载数据的函数传进去：

```dart
final fruits = UiStateNotifier<List<String>>();

void load() {
  fruits.run(() => api.fetchFruits());
}
```

`run` 会做三件事：

1. 把状态设为 `UiLoading`；
2. 调用 `api.fetchFruits()`；
3. 成功就把结果放进 `UiSuccess`，抛了异常就设为 `UiFailure`。

`UiStateNotifier` 本身就是一个 `ValueNotifier`，所以页面用 Flutter 自带的 `ValueListenableBuilder` 监听它：

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: fruits,
  builder: (context, state, child) {
    if (state.isLoading) {
      return const CircularProgressIndicator();
    }
    if (state.isFailure) {
      return TextButton(onPressed: load, child: const Text('重试'));
    }
    if (state.isSuccess) {
      final items = state.value!;
      return ListView(
        children: [for (final item in items) ListTile(title: Text(item))],
      );
    }
    return const SizedBox(); // UiInitial：还没发起请求
  },
)
```

用完之后和普通的 `ValueNotifier` 一样，要释放：

```dart
fruits.dispose();
```

能直接运行的完整例子在 [`example/`](example) 目录里。

## 刷新时保留旧列表

再次调用 `run` 时，新请求进行期间，当前的数据会保留下来。`state.hasValue` 表示有没有可显示的数据，`state.valueOrFallback` 用来取出这份数据：

```dart
if (state.isLoading && state.hasValue) {
  // 正在刷新：继续显示旧列表，上面加一个小进度条
  final items = state.valueOrFallback!;
  ...
}
```

如果刷新失败了，旧数据也同样还在。

## 显示错误信息

失败时状态是 `UiFailure`，错误就保存在它里面：

```dart
if (state is UiFailure<List<String>>) {
  return Text('加载失败：${state.error}');
}
```

## 修改状态

只用下面四个方法修改状态，不要自己写 `fruits.value = …`。

| 方法 | 作用 |
|---|---|
| `run(task)` | 发起一次请求 |
| `push(value)` | 直接放入新数据，比如 WebSocket 推送过来的 |
| `cancel()` | 取消进行中的请求，回到之前的数据（之前没有数据就回到 `UiInitial`） |
| `reset()` | 回到 `UiInitial` |

这四个方法都会顺带取消正在进行的请求，它的结果回来时会被丢掉。所以下面这种情况不会发生：

1. `run` 发出请求 A（比较慢）；
2. `run` 发出请求 B（比较快），页面显示了 B 的数据；
3. A 这时才回来，把 B 的新数据盖掉了。

在 `dispose()` 之后才回来的结果也一样会被忽略。

## 在 App 启动时设置（可选）

两个静态钩子，在 `main` 里设置一次：

```dart
void main() {
  // 每次请求失败、进入 UiFailure 时调用，比如用来记日志
  UiStateNotifier.onErrorObserver = (error, stackTrace) {
    print('请求失败：$error');
  };

  // 表示「请求被取消」的错误不进入 UiFailure。以 dio 为例：
  UiStateNotifier.cancellationTest = (error) {
    return error is DioException && error.type == DioExceptionType.cancel;
  };

  runApp(const MyApp());
}
```

## 分页

`UiPageNumberController` 按页加载列表，页码从 1 开始：

```dart
final pages = UiPageNumberController<String>(
  fetchPage: (page) async {
    final result = await api.fetchFruits(page: page);
    return PageResult(items: result.items, hasMore: result.hasMore);
  },
);

pages.refresh();  // 加载第一页（下拉刷新也用它）
pages.loadMore(); // 加载下一页，比如滚动到底部时
```

它提供三个可以监听的字段：

| 字段 | 类型 | 用途 |
|---|---|---|
| `listState` | `UiStateNotifier<List<T>>` | 列表本身：加载中、数据、或错误 |
| `loadMoreState` | `UiStateNotifier<void>` | 列表底部：加载更多时转圈，失败时显示重试按钮 |
| `hasMore` | `ValueNotifier<bool>` | 底部显示「没有更多了」 |

```dart
ValueListenableBuilder<UiState<List<String>>>(
  valueListenable: pages.listState,
  builder: (context, state, child) {
    if (state.isLoading && !state.hasValue) {
      return const CircularProgressIndicator();
    }
    if (state.isFailure && !state.hasValue) {
      return TextButton(onPressed: pages.refresh, child: const Text('重试'));
    }
    final items = state.valueOrFallback ?? [];
    return ListView(children: [for (final item in items) Text(item)]);
  },
)
```

用完调用 `pages.dispose()`。如果接口用的是游标而不是页码，就用 `UiPagedController` 配合 `CursorPageResult`。

## License

[MIT](LICENSE)
