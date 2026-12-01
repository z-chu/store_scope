# 多源 API 同时提供具名类和 record 简写

`listenable_kit` 的多源 builder 和计算值都给两种写法，都支持 2 到 10 个源。一种是按源个数写死的类：`ValueListenableBuilder2~10` 和 `ComputedNotifier2~10`，参数统一叫 `source1…source10`。另一种是 record 简写：`(a, b).build(...)` 和 `(a, b).computed(...)`。计算值原有的 `.computed2~10(b, ...)` 也保留。原因是 API 的形状先看人能不能读懂。现在代码越来越多由 AI 写，人只有看得懂才能介入。具名参数的类长得像 Flutter 自带的 `ValueListenableBuilder`，没见过这个库的人扫一眼就明白，所以文档先讲类，再介绍 record 简写。参数名用 `sourceN` 而不是 `first…tenth`，是为了照顾英文不熟的使用者。

单个源一开始只有 `.build` 简写，没有对应的类，是漏掉的，不是有意不做（2026-12-02 补上）。按同一个原则补了 `GatedValueListenableBuilder<T>`：参数和 Flutter 自带的 `ValueListenableBuilder` 一模一样（`valueListenable`、`builder: (context, value, child)`、`child`），只多一个可选的 `visible:`，从 `ValueListenableBuilder` 换过来只改类名。不叫 `ValueListenableBuilder1`，因为那样参数要叫 `source1`，和 Flutter 自带的对不上，替换时要连参数名一起改。`Gated` 前缀和 `GatedStreamBuilder`、`GatedNotifier` 一致。单源的 `.build` 现在就是它的简写。

同一天又把多源的也分成两套：`ValueListenableBuilder2~10` 不带门控，带门控的叫 `GatedValueListenableBuilder2~10`，`(a, b).build` 是后者的简写。原因见 [ADR 0004](0004-gated-builders-are-named-gated.md)。

## Considered Options

- **只用 record 写法，去掉按个数写死的类**：同一件事只有一种写法，元数也只需要在 extension 上维护。被否决，因为这类写法对没见过的人不直观，类的具名参数更好读。
- **合并成一个 `ComputedNotifier<T>` 类型，不让源的类型出现在字段类型里**：声明字段时更短。被否决，现有写法能照搬就照搬。

## Consequences

- 同一件事会有两到三种写法，元数也要在类和 extension 两边各维护到 10。
- 门控参数 `visible:` 要在带门控的类（`Gated…`）和 `.build` 上各加一份。
