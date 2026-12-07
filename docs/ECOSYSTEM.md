# 职责对照

| 公开项目 | 可核查的职责 | MoonTraceAlign 的交付 |
| --- | --- | --- |
| okMambaOut/moonpetri | 加权 P/T 模型、firing、BFS 可达性和死锁证据、受限 PNML 交换。 | 把日志消费位置纳入搜索状态，以可配置移动成本求最小偏离，输出可重放的同步、日志和模型移动。 |
| PM4Py | Python 流程挖掘工具，含 Petri 网最优对齐、多种搜索与实用数据接入。 | 供 MoonBit 调用的纯库、JSON CLI，以及能在 JavaScript、Wasm 和 Wasm GC 执行的相同内核。 |

核心新工作为有事件消费约束的最短路径搜索、重复标签和并发状态选择、成本与预算语义、逐步证据和独立验算。MoonPetri 的基础 P/T 语义与本项目领域相关，本项目的核心验收对象是 trace alignment。

对照依据为查到的公开接口与文档，检索时间为 2026 年 12 月。 [MoonPetri](https://mooncakes.io/docs/okMambaOut/moonpetri@0.1.0) · [PM4Py](https://pm4py-source.readthedocs.io/en/stable/_modules/pm4py/algo/conformance/alignments/petri_net/algorithm.html)
