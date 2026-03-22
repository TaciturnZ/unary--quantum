# AGENTS.md

## 项目使命
本仓库只服务于一个聚焦的研究目标：
验证量子辅助 bitstream 生成器（`Q-BSG`）是否能够缓解 unary/stochastic computing 中的相关性瓶颈，并进一步改善 unary multiplier 的整体代价-精度权衡。

目标不是证明量子辅助路径在所有情况下都更优。
目标是找出它在什么条件下更优、什么条件下不更优，以及两者之间的 crossover point 在哪里。

## 项目范围
第一阶段只做一个有说服力的核心实验，不铺完整论文栈。

第一阶段包含：
- 一个简单的 Verilog unary multiplier
- 一个经典 unary bitstream generator
- 一个量子辅助 unary bitstream generator 抽象
- 一个用于比较相关与去相关输入源的 testbench
- 用于批量 sweep、结果解析和 crossover 分析的 Python 脚本
- area / energy / latency / error / measurement-cost 代理指标

第一阶段不包含：
- 真实量子硬件接入
- 完整的 binary approximate MAC 基线
- 完整论文草稿
- 面向综合收敛的 RTL 面积与功耗结论
- 复杂 MAC datapath，除非后续明确需要

## 默认技术路线
默认采用 Verilog-first 工作流。

- Verilog 负责 datapath 行为和周期级仿真
- Python 负责实验编排、CSV 汇总和画图
- `Q-BSG` 被建模为 measured-randomness service，而不是量子算术 datapath
- unary multiplier 保持简单，使创新点集中在 bitstream generation 与 correlation management 上

## 核心研究问题
每一次有意义的修改，都应该帮助回答以下一个或多个问题：

1. 输入相关性会在多大程度上伤害 unary multiplication 的精度？
2. 在有限 measurement budget 下，`Q-BSG` 能否有效降低这种相关性？
3. 当 measurement cost、latency、proxy area 和 energy 都计入后，`Q-BSG` 在什么条件下值得使用？
4. classical generation 与 quantum-assisted generation 之间的 crossover point 在哪里？

## 必须产出的结果
任何实验或实现更新，都应当让下面这些输出更容易产生：
- 原始日志或 CSV 结果文件
- 每次运行对应的清晰参数记录
- 误差指标（`MAE`、`MSE` 或 absolute error）
- 基于统一代理指标的 total-cost 计算
- 至少一张面向 crossover 分析的图或表

不要只报告最佳结果。
必须保留量子辅助路径失效的区域，以及它并不占优的区域。

## 实现规则
- 优先使用简单、直接、可读的 RTL，不追求花哨写法。
- 保持模块接口稳定且可参数化。
- 相关性假设必须在代码注释或配置中显式说明。
- 不要把 measurement cost 混进一个模糊的 RNG cost 里。
- 尽量将 datapath 逻辑与 source-generation 逻辑分离。
- 在可读性更好的前提下，优先复用用户现有 unary Verilog 的编码风格。

## 指标规则
第一阶段对每种方案都应追踪以下指标：
- `error`
- `latency_cycles`
- `area_proxy`
- `energy_proxy`
- `measurement_cost`
- `total_cost`

统一总代价模型采用外部可配置权重：

`total_cost = alpha*area_proxy + beta*energy_proxy + gamma*latency_cycles + delta*measurement_cost`

不要把某一组权重写死成唯一正确答案。

## 实验规则
基线比较起步应至少包含：
- 经典 shared-source unary generation
- 经典 independent-source unary generation
- quantum-assisted unary generation

至少要 sweep 以下参数：
- 输入值 `(x, y)`
- bitstream length
- correlation mode
- measurement budget
- measurement energy proxy
- measurement latency proxy

第一阶段的强实验必须围绕 unary multiplication，而不是 MAC。
MAC 是第二阶段扩展。

## 约束与护栏
- 不要默认量子辅助路径更优。
- 不要把创新点挪到 multiplier 本体上；multiplier 应保持简单。
- 不要把第一阶段绑定到某个特定量子 SDK 或 backend。
- 不要让 Python 取代 RTL 仿真在核心 datapath 中的角色。
- 除非数据在明确假设下真正支持，否则不要把结论表述成“量子计算击败经典计算”。

## 协作要求
在新增代码或实验时，需要说明：
- 正在验证的假设是什么
- 使用了哪些前提假设
- 修改了哪些文件
- 这些结果会如何影响 crossover 分析

如果有不确定性，优先选择更小但更干净、更直接支撑核心主张的实验。
