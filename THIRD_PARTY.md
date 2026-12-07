# 来源与许可

MoonTraceAlign 的 MoonBit 源码、命令行和验证脚本依据公开的 P/T 网与最短路径语义独立编写，使用 Apache-2.0。项目开发使用 AI 辅助，接口、边界和结果以可复现文件为依据。

项目采用的同步、日志和模型移动是流程一致性检查的既有方法。PM4Py 提供相同领域的成熟实现及文档，算法定义参考其说明，项目源码没有复制 PM4Py 算法实现。 [PM4Py 最优对齐接口与算法](https://pm4py-source.readthedocs.io/en/stable/_modules/pm4py/algo/conformance/alignments/petri_net/algorithm.html)

`examples/pm4py/running-example.pnml`、`running-example.xes` 是 PM4Py 仓库的原始演示文件。固定提交为 `22ca3099ba0a4426695453fa1eeaf8fa62c4c381`，保留该仓库的 AGPL-3.0 许可文件。六个 `case-*.json` 由这些样例确定性转换，也属于这组样例材料。精确下载地址和 SHA-256 见 `SOURCE.json`。它们是公开演示数据。

核心运行时只依赖 MoonBit core。Python 标准库只承担样例转换和独立参考求解。JSON CLI 的 JavaScript 代码只读取文件、设置退出码和传递字符串，模型解析、搜索与证据生成由 MoonBit 执行。
