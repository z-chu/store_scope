# 门控 builder 默认开启，不可见时摘掉监听

`listenable_kit` 带门控的 builder（名字里有 `Gated` 的组件，以及 `.build()` 简写）默认按最近的 `VisibilityScope` 门控。哪些 builder 带门控，见 [ADR 0004](0004-gated-builders-are-named-gated.md)；0.1.x 里不带 `Gated` 的多源 builder 也门控，0.2.0 起不再如此。不可见时，builder 直接从数据源上摘掉监听；恢复可见时，不管期间有没有变化，都无条件重建一次。之所以摘监听而不是只挡重建：只要还挂着监听，ViewModel 里惰性的 `ComputedNotifier` 就以为有人在用，不可见期间仍会随上游每次变化重算。摘掉之后，整条派生计算链会自然停下，这正是做 LiveData 式门控的初衷。代价是摘了监听就不知道期间变没变，只能每次恢复都重建一次；我们认为这一次重建远比长时间白算便宜。`.gatedBy()` 用同一套语义。

## Considered Options

- **继续挂着监听，只挡重建**（solvfun-app 里 `GatedNotifier` 原来的做法）：恢复时只有真的变过才重建，原地修改的集合也能补上。被否决，因为 ViewModel 里的派生计算在不可见期间照样会跑。

## Consequences

- `GatedStreamBuilder` 是例外：订阅一直挂着，只挡重建。流一旦退订就可能丢数据（比如新币推送），而门控的原则是只挡下游、不暂停上游。
- 原地修改的数据源（`ListNotifier` 等）在不可见期间改过，恢复时靠那次无条件重建补上；如果有派生计算接在它下游，仍然要遵守 `ComputedNotifier` 原有的约定：源值当不可变值用。
