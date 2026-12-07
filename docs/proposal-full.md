# MoonTraceAlign 完整项目申报书

| 项目 | 内容 |
| --- | --- |
| 名称 | MoonTraceAlign 加权流程日志最优对齐库 |
| 申报账号 | 123123213weqw |
| 版本 | 0.1.0 |
| 核心语言 | MoonBit |
| 源码许可 | Apache-2.0，外部演示数据单独保留 AGPL-3.0 |
| 项目入口 | [GitHub](https://github.com/123123213weqw/moon-tracealign) · [MoonCakes](https://mooncakes.io/docs/123123213weqw/moon_tracealign@0.1.0) |

## 一、实际问题与使用方式

发布、审批、仓储、工单系统都会产生事件序列。观察到的序列可能漏记必要活动、多出系统重试或与预期顺序不同。并行流程中的先后次序变化也可以合法发生。核对者需要同时考虑日志与流程中的实际状态，找到成本最小、能到达指定最终状态的解释。

MoonTraceAlign 接收普通加权 P/T Petri 网和有限事件序列。用户定义每个位置的初始 token、最终 token，以及每个活动的输入、输出权重。程序将每条日志活动与使能 transition 同步，或用模型移动补出未观察到的活动，用日志移动解释额外观察到的事件。最终报告给出可重放轨迹、各步前后 token 和总偏离成本。

JSON CLI 可从现有工具导出的文件运行，公开 API 也可直接嵌入 MoonBit 的测试、分析或业务工具。与具体事件系统的连接由宿主负责，核心支持同名活动、多次重试和并行分支。

## 二、已实现功能与场景

每个 transition 有唯一 ID 和可重复的活动标签。标签为 null 时表示静默活动。输入弧和输出弧可以使用大于 1 的整数权重。同一活动标签出现在不同分支时，由实际 marking 和后续日志共同决定全局最优路径。初始和最终 marking 均明确给定，完成检查按所有位置的 token 逐项相等。

发布案例中，模型通过静默分支将构建和审核并行启动，发布 transition 需要两者完成。输入只记录 build、release，最优成本为 1，证据中出现 review 的模型移动。它用于复查缺失审核记录的具体解释，是否确实执行过审核仍需结合原系统事实。

仓储案例使用权重为 2 的打包和发运弧，日志多出 scan-extra。结果成本为 1，对应日志移动，发运仍要求满足模型的全部 token。工单案例允许 retry 自环，open、retry、retry、close 得到成本 0。三个案例为本项目构造输入，全部附完整 JSON。

## 三、搜索与证据机制

状态包含当前 marking 和已消费的日志位置。每个状态产生三类候选边。同步移动要求可见 transition 已使能且标签与下一条日志相同，同时推进模型和日志。日志移动只推进日志位置。模型移动执行 transition 而保留日志位置，静默 transition 的成本单独配置。

所有移动成本在 0 到 1,000,000 范围内。默认同步和静默移动成本为 0，日志和可见模型移动成本为 1。搜索用稳定二叉最小堆执行 Dijkstra，状态按完整 token 向量和日志位置去重。只在距离严格改善时更新前驱，零成本环不会重复产生同一状态的无限路径。最终状态以最小距离出队时，总成本具有全局最优性。

在实际访问的乘积图有 V 个状态、E 条候选边和 P 个位置时，搜索成本以 O((V+E) log E) 堆操作及 O(P) 向量处理为主。状态数取决于模型并发结构和 token 数量，不能从日志长度单独判断。

搜索结果存储移动序列和工作量统计。独立 replay 接口从初始 marking 重新执行，检查 transition 存在且使能、同步标签和事件位置一致、每步代价正确，最后必须消费完整日志并抵达精确最终 marking。JSON 报告携带 transition ID、标签、日志索引、前后 marking 和代价，便于上层工具标注具体记录。

## 四、输入边界和失败处理

核心库保留输入模型的独立副本。位置名与 transition ID 各自唯一，权重和 token 非负，所有弧向量长度必须匹配位置数。位置数上限 64，transition 上限 256，日志上限 10,000 个活动。CLI 接受最多 16 MB 的 UTF-8 普通文件，JSON 解析拒绝未知字段。

默认预算为 100,000 个保存状态、2,000,000 条探索边和每位置 1,000 个 token。可配置硬上限为 1,000,000 个状态、10,000,000 条边和每位置 1,000,000 个 token。输入网按照普通 P/T 语义使能，发现 firing 超过 token 预算时明确返回 limit。

当搜索预算内的状态空间闭合且找不到精确最终状态时报告 unreachable。预算耗尽报告 limit。结构、范围或标签错误报告 invalid。这三类结果具有独立机器字段与退出码。时序、颜色、抑制和 reset arc 属于不同模型语义，当前 JSON 模式对这类字段返回错误。

## 五、公开样例与独立验证

公开数据采用 PM4Py 仓库固定提交 22ca3099ba0a4426695453fa1eeaf8fa62c4c381 的 running-example.pnml 与 running-example.xes。原始 PNML 有 9 个位置、10 个 transition，含静默分支、选择与重复处理，XES 有六条演示日志。转换脚本只提取这两份固定文件的模型、权重、初始最终 marking 和 concept:name，原始文件保留来源和 SHA-256。该脚本的兼容目标为附带文件。

六条原始日志均得到最优成本 0。验证额外为每条日志构造移除首个活动与插入无关活动的两个变体，共 12 条。Python 参考先在纯模型层完整枚举有限 firing 图，再显式构造日志位置乘积图，以 Bellman-Ford 完整松弛求最短成本。参考实现使用 Python 标准库，独立于 MoonBit 的按需堆搜索。

固定种子 20261208 生成 120 个有限加权网，覆盖重复标签、静默环、不同成本、空日志和不可达最终状态。验证逐项比较最优成本，并从 JSON 证据独立重放成功轨迹。CLI 另检验两个预算错误与三个非法输入。完整报告由 scripts/verify.py 写入 _build/verification.json。

本地 JavaScript、Wasm、Wasm GC 各通过 10 项单测，覆盖并发的两种观察顺序、输入副本、严格最终 marking、权重、非零同步成本、错误证据与三类失败。GitHub CI 配置包含这三个目标和 Linux Native，执行 check、build、test。JavaScript 作业额外运行完整外部样例与差分验证。

## 六、复现与交付

```sh
git clone https://github.com/123123213weqw/moon-tracealign.git
cd moon-tracealign
moon run cmd/main --target js -- examples/release.json
moon run cmd/main --target js -- examples/pm4py/case-1.json
moon test --target js --deny-warn
python scripts/verify.py
```

公开 API 包括 Net::new、align、replay、net_from_json 与 run_request，附生成接口文件。交付还包括三份本地示例、两份原始公开演示文件、六份归一日志、可复现转换脚本、独立参考验证、四后端 CI 和简版申报书。

原创 MoonBit 代码和脚本使用 Apache-2.0。PM4Py 原始演示及归一材料在 examples/pm4py 下保留 AGPL-3.0 许可。同步乘积和最短路径来自既有一致性检查方法，代码使用 AI 辅助开发，验证与边界依据实际执行结果填写。 [来源与许可](../THIRD_PARTY.md) · [生态职责对照](ECOSYSTEM.md) · [简版申报书](proposal.md)
