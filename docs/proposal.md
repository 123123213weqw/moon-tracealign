# MoonTraceAlign 项目申报书

**0.1.0 · 加权流程模型与事件日志的最优对齐库**

申报账号为 123123213weqw，核心实现语言为 MoonBit，原创源码使用 Apache-2.0。

业务系统日志常有漏记、多记或重试。并行流程也允许合法事件次序变化。MoonTraceAlign 将日志对齐到有明确初始、最终状态的加权 P/T Petri 网，给出最小偏离成本和逐步 token 状态，帮助开发者定位需要核对的活动。输入和结果均可由其他 MoonBit 工具调用。

本版实现同步、日志与模型三类移动，支持静默活动、同名标签、循环、并发和加权弧。Dijkstra 在日志位置与 marking 的乘积图中求解。成功消费所有事件并到达精确最终 marking，证据可用独立 replay 接口重新检查。不可达、输入错误与资源上限分别报告。

| 已实现案例 | 输入 | 可复现结果 |
| --- | --- | --- |
| 发布前置条件 | 日志只含构建和发布，模型还要求并行审核。 | 最优代价 1，证据补出审核后再发布。 |
| 加权库存发运 | 两个库存 token 先打包再发运，日志多出扫描。 | 最优代价 1，证据定位额外扫描。 |
| 重复处理 | open 后重试两次再 close。 | 完整匹配，最优代价 0。 |

三个案例为构造模型。另用 PM4Py 固定来源的 PNML 和 XES 演示，六条原始日志均得到代价 0。独立验证先完整枚举 firing 图，再以 Bellman-Ford 求乘积图最短成本，覆盖 120 个固定种子随机网、六条公开日志与 12 条变体，并逐步重放成功结果。本地 JavaScript、Wasm、Wasm GC 各通过 10 项单测，四后端检查由 GitHub CI 配置执行。

```sh
moon run cmd/main --target js -- examples/release.json
python scripts/verify.py
```

库适用普通加权 P/T 网、非负整数移动成本和有限事件序列，分别设置状态、边和 token 预算。PM4Py 原始样例及其转换数据保留 AGPL-3.0 许可，原创代码与验证脚本采用 Apache-2.0。

[GitHub](https://github.com/123123213weqw/moon-tracealign) · [MoonCakes 0.1.0](https://mooncakes.io/docs/123123213weqw/moon_tracealign@0.1.0) · [完整申报书](proposal-full.md) · [公开演示来源](../examples/pm4py/SOURCE.json)
