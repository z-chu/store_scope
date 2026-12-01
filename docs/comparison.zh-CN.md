# 与替代方案对比

> English: [comparison.md](comparison.md)

在 Flutter 里挑选状态管理和依赖注入方案，等于是在一堆各自捆绑了一套理念的包里做选择：它们往往还附带自己的响应式模型、代码生成流程或全局状态约定。本文把 store_scope 和最常用的几个方案放在一起对照，帮你根据**每个库实际做了什么**，而不是它宣称做了什么，来做决定。

## 核心问题：你要解决的是什么？

平时统称为「状态管理」的，其实是两个互相独立的问题：

- **生命周期管理**：哪些对象存在、存在多久、由谁负责清理。在以 widget 树为作用域的世界里，这才是真正的难点。ViewModel 比它所在的页面活得久，就是内存泄漏；比页面先消失，就会崩溃。
- **响应式**：界面怎么知道状态变了。这个问题早就有成熟的答案：`ValueNotifier`、`ChangeNotifier`、signals、`StreamBuilder`、Bloc，任你挑选。

store_scope 把这两件事拆开。它用一个以 widget 树为作用域、按引用计数释放的依赖注入容器来解决生命周期，并且**刻意不提供任何自己的响应式机制**。你继续用你的 `ValueNotifier`、你的 signals、你的 Bloc，store_scope 只保证它们在正确的时机被创建和销毁。

## 各方案怎么工作，差别在哪

### Riverpod

Riverpod 是一个编译期安全的「依赖注入 + 响应式」框架。`ref.watch`、`ref.listen`、`AsyncValue` 这几样东西组成了一套完整的响应式层。它功能强大，但约定也强：用了 Riverpod，状态层就要按 `AsyncValue` 来写，widget 就要用 `ref.watch` 来读。

和 store_scope 的差别：

- **代码生成是官方推荐的写法。** Riverpod 的文档推荐用 `@riverpod` 注解配合 `riverpod_generator` 定义 provider。store_scope 只用普通的 Dart 构造函数，没有构建步骤，也没有生成文件。
- **没有 ViewModel 式的生命周期。** Riverpod 的 `Notifier` 用 `build()` 做初始化，清理逻辑要通过 `ref.onDispose` 一个个注册。store_scope 的 `ViewModel` 有固定的 `init()` / `dispose()`，资源用 `addCloseable` / `addSubscription` 登记一次，释放时统一执行。
- **响应式是绑在一起的。** 在 Riverpod 里，重建 widget 靠 `ref.watch`，异步状态靠 `AsyncValue`。在 store_scope 里，ViewModel 内部用什么响应式类型都行（`ValueNotifier`、signals、Bloc），页面用它们各自原生的 builder（`ValueListenableBuilder`、`Watch`、`BlocBuilder`）。
- **释放的依据不同。** Riverpod 的 `autoDispose` 看的是「还有没有监听者」：没人 watch 了就销毁。store_scope 看的是「还有没有作用域绑定它」：同一个实例可以被多个 widget 绑定，最后一个绑定它的 widget 离开时才销毁，和有没有在监听无关。

### provider（package:provider）

最早的 Flutter 依赖注入 widget。`Provider<T>` 把一个值放进 widget 树，后代按**类型**找到它。它简单、到处都在用，但它的设计早于「依赖注入容器」这个思路。

和 store_scope 的差别：

- **按类型查找，而不是按定义查找。** 同一棵子树里要放两个 `Repository`，就得用不同的包装类型或嵌套 provider 来区分。store_scope 的 provider 由它的**定义对象**（一个顶层的 `final`）来标识，同一类型的多个实例可以自然共存。
- **组合依赖要靠嵌套和转接。** 一个 `UserService` 需要 `Repository` 时，要用 `ProxyProvider` 之类的方式把它们连起来，并注意 widget 树里的先后顺序。store_scope 的 provider 拿到一个 `StoreSpace`，直接 `space.bind(childProvider)` 取依赖，被取的依赖会跟着它一起释放。
- **没有 ViewModel 生命周期。** `ChangeNotifierProvider` 会调用 `ChangeNotifier.dispose()`，但没有 `init()` 钩子，没有 `addCloseable` / `addSubscription` 这样的统一登记，也没有「先释放依赖、再释放自己」的顺序保证。
- **清理要自己写。** 不是 `ChangeNotifier` 的对象，要在 `Provider` 的 `dispose:` 参数里自己写清理逻辑。store_scope 对每个实例做引用计数，最后一个作用域消失时精确释放。

### get_it（常配合 injectable）

get_it 是经典的服务定位器：启动时注册，之后在任何地方按类型取出来，本质上是一个全局的 `Map<Type, Factory>`。injectable 在它之上加了注册代码的生成。

和 store_scope 的差别：

- **设计上就是全局的。** 每次解析都查同一个全局注册表。get_it 也有 `pushNewScope` / `popScope`，但作用域要你自己手动推入和弹出，和 widget 树没有关系。store_scope 的实例存放在 widget 树里的 `StoreScope` 中，不同的 `StoreScope` 子树各自独立，没有全局单例。
- **没有 widget 树生命周期。** 实例一直存在，直到你显式注销或 App 退出，没有「页面离开时自动释放」这个概念。store_scope 把实例绑定到随 widget 消失的作用域上。
- **不会自动释放。** `dispose()` 什么时候调要你自己管。store_scope 在绑定的作用域消失、或 Store 卸载时，自动执行 `ViewModel.dispose()` 和所有登记过的清理回调。
- **参数只用来创建，不用来区分实例。** `registerFactoryParam` 可以带参数创建实例，但每次都是新建的；想按参数复用同一个实例，要自己做缓存或用命名注册。store_scope 的 `Provider.withArgument` 按参数的**值**区分实例：`userProvider(42)` 和 `userProvider(7)` 是两个实例，同一个 id 拿到的是同一个，`List` / `Map` / `Set` 这类参数也按内容比较。

#### 和 store_scope 一起用

get_it 和 store_scope 并不冲突，一个管全局，一个管页面，可以放在同一个项目里分工：

- **get_it** 管那些和页面无关、从 App 启动活到退出的东西：网络客户端、数据库、仓库（Repository）、长期运行的服务。它们在 widget 树之外也能取到，比如后台任务、推送回调里。
- **store_scope** 管页面的 ViewModel：跟着页面创建、跟着页面释放，页面之间按需共享。

ViewModel 需要的全局服务，在 provider 里直接从 get_it 取：

```dart
final getIt = GetIt.instance;

void main() {
  // 全局服务：启动时注册，活到 App 退出
  getIt.registerLazySingleton<ShopApi>(() => ShopApi());
  getIt.registerLazySingleton<CartService>(() => CartService(getIt<ShopApi>()));

  runApp(const StoreScope(child: ShopApp()));
}

// 页面的 ViewModel：由 store_scope 创建和释放，依赖从 get_it 取
final productsProvider = ViewModelProvider(
  (space) => ProductsVm(getIt<ShopApi>(), getIt<CartService>()),
);
```

这样分工之后，全局的东西都在 get_it 里注册，就不需要再用 store_scope 的 `Provider.shared` 定义一遍，同一样东西只放在一个地方。测试时，全局服务在 get_it 里换成假的，ViewModel 照常用真的。

### GetX

GetX 把依赖注入、响应式、路由和一堆工具打包在一个库里。`Get.put` / `Get.find` 的服务定位加上 `Obx` / `GetBuilder` 的响应式，做快速原型非常方便。

和 store_scope 的差别：

- **全局定位器。** `Get.put` 和 `Get.find` 操作的是一个全局注册表，做不出多个互相独立的作用域。store_scope 的实例存放在 widget 树里的 `Store` 中，没有全局状态。
- **响应式是捆绑的。** `Obx` 和 `.obs` 是 GetX 的方式，混用别的响应式类型会很别扭。store_scope 不关心响应式，ViewModel 里用 `ValueNotifier`、signals、Bloc 都可以。
- **Controller 的生命周期依赖配置。** `GetxController` 有 `onInit()` / `onClose()`，但什么时候被删除，取决于路由、`Bindings` 和 `SmartManagement` 的配置，配错了就会提前销毁或一直不释放。store_scope 的引用计数是结构性的：`space.bind` 计数加一，作用域消失计数减一，归零就释放，没有需要调的开关。
- **依赖之间没有释放顺序。** 一个 controller 可以 `Get.find` 另一个，但谁先释放没有保证。store_scope 保证由内而外释放：作用域消失时，一个实例通过 `space.bind` 绑定的所有依赖，会在它自己的 `dispose()` 之前被释放。

## 汇总

| | store_scope | Riverpod | provider | get_it | GetX |
|---|:---:|:---:|:---:|:---:|:---:|
| 跟着 widget 树自动释放 | 是 | 是（autoDispose） | 部分 | 否 | 视配置而定 |
| 依赖组合，并随父实例一起释放 | 是 | 是 | 靠 ProxyProvider | 手动 | 手动 |
| ViewModel 式的 `init` / `dispose` | 是 | `build` + `ref.onDispose` | 否 | 否 | `onInit` / `onClose` |
| 按参数区分实例 | 是 | 是（family） | 否 | 需自己缓存 | 靠 tag |
| 不需要代码生成 | 是 | 可选，但官方推荐生成 | 是 | 配合 injectable 时需要 | 是 |
| 不绑定响应式 | 是 | 否 | 偏向 ChangeNotifier | 是 | 否 |
| 没有全局单例 | 是 | 是 | 是 | 否 | 否 |
| 测试时替换依赖 | `overrides` | `overrides` | 包一层 provider | 重新注册 | 重新 put |

## 怎么选

- 想要**一个框架包办一切**，包括路由和各种工具，并且接受它的写法：GetX。
- 已经在用 Riverpod，喜欢 `AsyncValue` 和编译期检查，不介意代码生成：继续用 Riverpod 没问题。
- 只需要在 widget 树里传几个值，不需要依赖组合和生命周期管理：provider 就够了。
- 已经用 get_it 管理全局服务：不用换掉它，让它继续管全局，页面的 ViewModel 交给 store_scope，见[上面的写法](#和-store_scope-一起用)。
- 想要**页面级的 ViewModel、自动释放、依赖组合，同时保留自己选的响应式方案**：这正是 store_scope 做的事情。搭配同仓库的 [listenable_kit](../packages/listenable_kit/README.zh-CN.md) 和 [ui_state_kit](../packages/ui_state_kit/README.zh-CN.md)，用 Flutter 自带的 `ValueNotifier` 就能覆盖大部分需求。
