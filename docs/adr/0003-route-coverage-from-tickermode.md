# 「被路由盖住」用 TickerMode 判断，不用 NavigatorObserver

`VisibilityScope` 判断自己所在的路由有没有被不透明路由盖住，读的是 Flutter 自带的 `TickerMode`，不注册任何 `NavigatorObserver`。Flutter 的 `Overlay` 会给不透明 entry 下面仍然保留状态的页面包上 `TickerMode(enabled: false)`，路由的 opaque 标记只在转场动画结束时才生效，一开始反向动画就撤掉，这正好就是我们要的「被盖住」：dialog 和 bottom sheet 不算，push 整页的动画结束才算，pop 一开始就恢复。而且 TickerMode 会沿着嵌套一路 AND 下来，所以多个 Navigator、嵌套 Navigator 不需要任何配置就都正确。为此付出的代价是：依赖的是 Flutter 的实现行为，文档并没有承诺它表示可见性，所以 listenable_kit 用测试把这个行为钉住；TickerMode 在 build 阶段通知，`VisibilityScope` 要把翻转推迟到这一帧结束；listenable_kit 的下限提到 Flutter 3.41，才能用不废弃的 `TickerMode.getValuesNotifier`。

## Considered Options

- **使用者在每个 Navigator 上注册一个 `VisibilityRouteObserver`**（solvfun-app 的 `RouteCoverageObserver` 是全局单例的版本）：scope 可以通过 `ModalRoute.of(context)!.navigator!.widget.observers` 找到自己所在 Navigator 上的那个。在 build 之外通知，push 一开始就翻转。被否决，因为每个 Navigator 都要手动注册，漏掉一个就会悄悄判错；而我们只需要一个 bool，用不上 observer 才能提供的东西（变化原因、区分 visible 和 active）。
- **依赖 [lifecycle](https://pub.dev/packages/lifecycle) 包当来源**：它的 1.0 是一棵完整的生命周期树。被否决，因为它同样要为每个 Navigator 手动配置，还会把 5 个阶段的模型带给所有使用者。需要它的项目可以自己把它转成 `ValueListenable<bool>` 接进来。

## Consequences

- 使用者自己为了别的原因包了 `TickerMode(enabled: false)`，那块会被当成不可见；需要的话用 builder 的 `visible:` 覆盖。
- `CupertinoTabScaffold` 没选中的 tab、`Visibility(maintainState: true, visible: false)` 隐藏的子树，会自动算作不可见。
