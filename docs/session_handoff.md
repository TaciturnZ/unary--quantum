# 会话交接记录

## 当前项目位置
当前项目唯一有效路径为：
`/Users/zhengweng/Research/unary-quantum`

旧路径 `~/Documents/unary- quantum` 已删除，不再作为项目入口使用。

## 当前共识
本项目当前不以写论文为第一目标，而是先做一个能够验证 idea 的强实验。

核心想法：
- 研究主题是 quantum-assisted unary computing
- 重点不是证明量子方案全面优于经典方案
- 重点是验证 `Q-BSG` 是否能够缓解 unary/stochastic computing 中的相关性瓶颈
- 最终需要找出 crossover point：在哪些条件下 quantum-assisted 才值得

## 已确定的方向
- 实现风格采用 Verilog-first
- Python 只负责实验编排、批量 sweep、结果解析与 crossover 分析
- 第一阶段只做 unary multiplier，不先扩展到完整论文或复杂 MAC
- 量子部分先抽象为 measured-randomness service，不绑定真实量子硬件
- multiplier 本体保持简单，研究重点放在 bitstream generator、相关性和 measurement cost 上

## 为什么选 Verilog-first
用户明确提出：
- unary multiplication 本体非常简单
- 如果目标是做有说服力的硬件仿真，应优先采用 Verilog 而不是 Python-only

当前结论：
- Verilog 负责 datapath 和周期级行为
- Python 负责结果收集与分析

## 参考过的历史代码
用户提供了之前的 unary adder 仓库：
- 仓库名：`Unary_add`
- 关键分支：`master`

已检查到的结构特点：
- 存在多个目录：`Unary_add_1_3` 到 `Unary_add_1_16`
- 采用 `read_or_write` + `count` + `dout` 的 unary 风格
- 这种风格可直接迁移到 unary multiplier

对 multiplier 的判断：
- adder 的累加规则更复杂
- unary multiplier 只需要在 `A && B` 时累加 `count`
- 因此 multiplier datapath 本体不难，真正有研究价值的是 bitstream 生成与去相关能力

## 已写入仓库的文档
### 1. `AGENTS.md`
用途：
- 固定项目使命、范围、实验目标与协作规则
- 明确不追求默认让量子方案取胜
- 明确第一阶段实验必须围绕 unary multiplication 展开

### 2. `docs/rtl_experiment_spec.md`
用途：
- 给出第一批 Verilog 与 Python 文件的接口蓝图
- 固定 testbench 输出字段与 crossover 分析输入格式
- 规定分阶段里程碑

### 3. `configs/experiment_grid.example.yaml`
用途：
- 提供实验 sweep 的参数样例

## 当前建议的文件结构
- `AGENTS.md`
- `docs/rtl_experiment_spec.md`
- `docs/session_handoff.md`
- `configs/experiment_grid.example.yaml`
- `rtl/`
- `tb/`
- `scripts/`
- `results/raw/`
- `results/plots/`

## 已冻结的实验目标
第一阶段实验要回答的问题是：

在固定 bitstream length、相关性模式、measurement budget 和代理成本下，
`Q-BSG` 是否能够在 unary multiplier 上显著改善误差-代价权衡，
并出现明确的 crossover 区域。

## 第一阶段计划
### 1. RTL 模块
计划优先实现：
- `rtl/unary_multiplier.v`
- `rtl/bsg_classical.v`
- `rtl/bsg_qassist.v`
- `tb/tb_multiplier_compare.v`

### 2. Python 脚本
计划后续实现：
- `scripts/run_sweep.py`
- `scripts/parse_results.py`
- `scripts/find_crossover.py`

### 3. 输出目标
至少需要产出：
- 原始实验日志
- 标准化 CSV
- 至少一张 crossover 图
- 一个明确结论：Q-BSG 在什么条件下值得用，在什么条件下不值得用

## 指标共识
第一阶段至少比较：
- `error`
- `latency_cycles`
- `area_proxy`
- `energy_proxy`
- `measurement_cost`
- `total_cost`

总代价采用加权代理模型：
`total_cost = alpha*area_proxy + beta*energy_proxy + gamma*latency_cycles + delta*measurement_cost`

## 已回答过的环境问题
### 1. 为什么项目最初在 Documents
这通常只是因为项目最初从该目录打开，不代表 Codex 强制项目必须放在 Documents。

### 2. Codex 左侧线程是否等于整个项目目录
不是。
左侧更偏向“线程/会话”视图，不是完整文件管理器。

### 3. 项目目录是否可以改到别处
可以，当前已迁移到：
`/Users/zhengweng/Research/unary-quantum`

## 关于线程迁移的限制
需要明确：
- 我可以移动项目目录
- 我可以创建、删除、整理项目文件
- 我不能直接修改 Codex 应用内部的线程归属元数据
- 我也不能把旧线程的 UI 历史真正合并进新项目的线程列表

因此，为了不丢失上下文，这份文档被用作“项目内交接记录”。

## 推荐的下一步
直接在当前新项目中继续实现第一批 RTL 骨架：
1. `rtl/unary_multiplier.v`
2. `rtl/bsg_classical.v`
3. `tb/tb_multiplier_compare.v`

如果第一版 classical path 能跑通，再接着补：
4. `rtl/bsg_qassist.v`
5. `scripts/run_sweep.py`
6. `scripts/find_crossover.py`
