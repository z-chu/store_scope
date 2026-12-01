# 带门控和不带门控的 builder 分成两套，名字里有 Gated 的才门控

`listenable_kit` 的 builder 分成两套。`ValueListenableBuilder2~10` 是 Flutter 自带 `ValueListenableBuilder` 的多源版，和它一样不带门控，一直监听，也没有 `visible:` 参数。带门控的叫 `GatedValueListenableBuilder`（单源）和 `GatedValueListenableBuilder2~10`（多源），参数和对应的不带门控版本一样，只多一个可选的 `visible:`，从不带门控换成带门控只改类名。简写 `.build` 和 `(a, b).build` 对应带门控的版本。

原因是名字和 Flutter 自带的组件一样，读者就会认为行为也一样。0.1.x 里 `ValueListenableBuilder2~10` 默认带门控，名字却看不出来；补上单源的 `GatedValueListenableBuilder` 之后，同样带门控的组件有的叫 `Gated`、有的不叫，用户读文档时直接问「`ValueListenableBuilder` 怎么就自带门控了」（2026-12-02）。现在规则只有一条：名字里有 `Gated` 的才门控。

## Considered Options

- **把多源的改名为 `GatedValueListenableBuilder2~10`，旧名字留成废弃别名**：不破坏已有代码。被否决，因为 `ValueListenableBuilder2` 这个名字本身就该是 Flutter 组件的多源版，留着它当门控组件的别名，只会把错误的含义再延续一个版本。
- **不改 API，只在文档里说明 `ValueListenableBuilder2~10` 也带门控**：被否决，名字骗人，文档补不回来。

## Consequences

- 这是不兼容的改动：`ValueListenableBuilder2~10` 不再门控，也去掉了 `visible:`。想保留门控的调用方要换成 `GatedValueListenableBuilder2~10`，只改类名。listenable_kit 因此升到 0.2.0。
- [ADR 0001](0001-builders-gate-by-detaching.md) 的门控语义（不可见时摘掉监听、恢复时无条件重建一次）不变，只适用范围从「所有 builder」缩小到名字里有 `Gated` 的组件和 `.build` 简写。
- 不带门控的 `ValueListenableBuilder2~10` 内部复用同一套监听代码，传入恒为可见的门，所以换数据源、释放监听的行为和带门控的版本一致。
