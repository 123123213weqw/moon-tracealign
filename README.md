# MoonTraceAlign 0.1.0

把业务事件日志与加权 Petri 网对齐，给出到达精确最终状态所需的最小偏离代价，以及可逐步重放的解释。并行流程可以按不同顺序执行，循环允许重复，同名活动由实际 token 状态决定选择。核心库是纯 MoonBit，Node.js 只承担命令行文件读取。

## 复现三个场景

安装 MoonBit 和 Node.js 22.3 以上，从仓库根目录执行。

```sh
moon run cmd/main --target js -- examples/release.json
moon run cmd/main --target js -- examples/warehouse.json
moon run cmd/main --target js -- examples/helpdesk.json
```

| 输入 | 事件记录与流程 | 结果 |
| --- | --- | --- |
| release.json | 构建与审核并行，发布须等待两者完成。日志只记录 build、release。 | 代价 1，补出缺少的 review 模型移动，然后合法发布。 |
| warehouse.json | 每次打包消耗两个库存 token，发运消耗两个已打包 token，日志多出 scan-extra。 | 代价 1，把额外扫描记录作为日志移动。 |
| helpdesk.json | open 以后可以重复 retry，close 才进入最终状态。 | open、retry、retry、close 完整匹配，代价 0。 |

这三个输入为可审查的构造案例。另附 PM4Py 官方演示中的原始 PNML 与 XES、固定来源、六条归一日志及转换脚本。原始六条日志的最优代价均为 0，移除或插入活动后的结果另由完整图参考求解器复核。 [外部样例来源](examples/pm4py/SOURCE.json) · [样例许可](examples/pm4py/LICENSE)

## 库调用

```sh
moon add 123123213weqw/moon_tracealign@0.1.0
```

在调用包的 `moon.pkg` 中导入 `"123123213weqw/moon_tracealign" @align`。

```mbt
let net = @align.Net::new(
  ["start", "end"],
  [{ id: "ship", label: Some("ship"), consume: [2, 0], produce: [0, 2] }],
  [2, 0],
  [0, 2],
)
let result = @align.align(net, ["ship"])
let witness = @align.replay(net, ["ship"], result.moves)
assert_eq(result.cost, 0L)
assert_eq(witness.marking, [0, 2])
```

`align` 接受可选 `costs` 和 `limits`。`replay` 重新检查每一步的使能条件、标签、代价、消费位置和最终 marking。公开 Net 保存输入的独立副本，返回 marking 也为独立数组。完整签名见生成的 `pkg.generated.mbti`。

## 输入与输出

请求包含 `net` 和 `trace`。`net.places` 是唯一位置名，`net.initial` 与 `net.final` 是同长度的非负 token 数组。每个 transition 含唯一 `id`、可重复的可见 `label`、按位置排列的 `consume`、`produce` 权重。空标签用 JSON `null` 表示静默活动。

默认同步移动代价为 0，仅日志和可见模型移动各为 1，静默模型移动为 0。所有代价都可配置为 0 到 1,000,000。取代活动通常通过日志移动与模型移动的组合表达。成功需要同时消费完整日志并到达与 `net.final` 每个位置完全相同的 marking。

输出的 `steps` 逐项包含移动类别、transition ID、活动标签、日志位置、单步代价和前后 marking。`cost` 为全局最小总成本，`visited_states`、`discovered_states` 和 `explored_edges` 描述搜索工作量。确定的模型不可达输出 `unreachable`。搜索预算不足输出 `limit`，错误输入输出 `invalid`。命令行退出码依次为成功 0、不可达或预算 1、输入错误 2。

## 算法和范围

搜索状态由 `(marking, consumed_events)` 组成。Dijkstra 对同步、仅日志、仅模型三类边按非负成本搜索，最小距离状态出队时才确认成功。相同状态只接受严格更小成本，因此零成本静默环会终止。并发、重复标签、加权弧和重复活动直接由 P/T 网的使能与 firing 语义处理。

支持普通加权 place/transition 网，分别给定初始和最终 marking。库限制每网 64 个位置、256 个 transition，每日志 10,000 个活动，每个 token/arc 值最多 1,000,000。默认保存 100,000 个乘积状态、探索 2,000,000 条边、每位置最多观察 1,000 个 token。用户可调预算，硬上限为 1,000,000 个状态和 10,000,000 条边。对启用后的 firing 发现 token 超出预算时返回 limit。这一预算约束不改变模型的使能语义。

JSON 层提供模型与日志交换，PNML/XES 演示转换脚本只针对附带的固定样例。时序、颜色、抑制、reset arc 需要不同语义，输入模式会拒绝相应额外字段。最大状态数和边数限制计数，实际运行时间与 token 向量长度和重复候选有关。

## 验证

```sh
moon test --target js --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
python scripts/verify.py
```

本地三个后端各通过 10 项单测，覆盖并发分支、加权弧、同名活动、非零同步成本、零成本循环、预算、不可达、错误 witness 和输入副本。Python 先完整枚举 firing 图，再在完整乘积图上用 Bellman-Ford 松弛，与核心堆搜索分开实现。验证包括 120 个固定种子随机网、六条公开日志、12 条公开日志变体、三个案例及五项 CLI 错误输入，并独立重放每条成功轨迹。报告写入 `_build/verification.json`。

GitHub CI 配置覆盖 JavaScript、Wasm、Wasm GC 和 Linux Native。 [验证脚本](scripts/verify.py) · [CI](.github/workflows/ci.yml) · [职责对照](docs/ECOSYSTEM.md) · [一页申报书](docs/proposal.md) · [完整申报书](docs/proposal-full.md) · [来源与许可](THIRD_PARTY.md)
