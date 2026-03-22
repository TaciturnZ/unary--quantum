# unary-quantum

## 项目一句话
本项目研究一个非常具体的问题：
在保持 unary multiplier 本体简单的前提下，量子辅助 bitstream generator (`Q-BSG`) 是否能够缓解相关性带来的精度损失，并在计入 measurement cost 后改善整体 cost-accuracy tradeoff。

## 核心 idea
这个项目不试图证明量子路径一定更优，也不把创新点放在 multiplier datapath 本体上。

第一阶段只回答一个聚焦的问题：

- 当 unary/stochastic computing 的输入 bitstream 存在相关性时，误差会恶化到什么程度？
- 当我们允许一个带 measurement budget 的 quantum-assisted randomness service 时，它能否在某些条件下更好地去相关？
- 当 area/energy/latency/measurement cost 一起计入后，`Q-BSG` 在什么条件下值得使用？
- classical 与 quantum-assisted generation 的 crossover point 在哪里？

## 研究边界
本仓库当前研究的是：

- simple unary multiplier
- simple bitstream generation
- correlation management
- crossover analysis

本仓库当前不研究的是：

- 真实量子硬件接入
- 复杂 MAC datapath
- 把 unary multiplication 本体做成确定性重编码算法
- 签核级面积和功耗结论

这意味着第一阶段默认采用如下建模：

- multiplier 保持简单，避免把研究贡献挪到 datapath 本体
- `Q-BSG` 被看作 measured-randomness service，而不是量子算术模块
- classical shared-source、classical independent-source、qassist 三条路径必须同时保留
- 必须保留 qassist 不占优甚至失败的区域，不能只挑最好结果

## 仓库结构
- `rtl/`
  - `unary_multiplier.v`
  - `bsg_classical.v`
  - `bsg_qassist.v`
- `tb/`
  - `tb_multiplier_compare.v`
- `scripts/`
  - `run_sweep.py`
  - `parse_results.py`
  - `find_crossover.py`
- `configs/`
  - `experiment_grid.example.yaml`
- `results/raw/`
- `results/plots/`
- `docs/`
  - `rtl_experiment_spec.md`
  - `session_handoff.md`

## 第一阶段实验假设
这一版代码采用以下明确假设：

1. 数值采用 rate-coded unary/stochastic encoding，`P(bit=1)` 由阈值比较近似实现。
2. classical baseline 至少包含两类：
   - shared random source
   - independent random source
3. qassist 路径通过更频繁或更强的 decorrelation 混合来改善相关性，但每次 measurement 都显式计入成本。
4. testbench 中的 `measurement_budget` 先按 A/B 两路均分，这是第一版可解释且简单的系统级假设。
5. `area_proxy`、`energy_proxy`、`latency_cycles`、`measurement_cost` 都是第一阶段代理指标，不代表综合后真实芯片数字。

## 结果字段
每个实验 case 都应输出一行机器可解析结果：

```text
RESULT,scheme=qassist,x=64,y=96,stream_length=256,corr_mode=2,measurement_budget=32,measurement_count=28,product_true=0.093750,product_est=0.101562,abs_error=0.007812,mse_term=0.000061,latency_cycles=282,area_proxy=12.000000,energy_proxy=394.000000
```

后处理会进一步补出：

- `measurement_cost`
- `total_cost`
- `wins_against_classical`

其中：

```text
total_cost = alpha*area_proxy + beta*energy_proxy + gamma*latency_cycles + delta*measurement_cost
```

## 推荐流程
1. 用 `tb/tb_multiplier_compare.v` 跑单个 case，确认日志格式正确。
2. 用 `scripts/run_sweep.py` 根据配置展开 sweep。
3. 用 `scripts/parse_results.py` 将原始日志汇总成标准化 CSV。
4. 用 `scripts/find_crossover.py` 计算 crossover summary，并输出图表。

## 当前状态
项目第一版骨架已经就位，`iverilog` / `vvp` 已可用，推荐从下面命令开始：

```bash
python3 scripts/run_sweep.py --config configs/experiment_grid.example.yaml
python3 scripts/parse_results.py --input-glob "results/raw/*.log" --output results/raw/parsed_results.csv
python3 scripts/find_crossover.py --input results/raw/parsed_results.csv
```

## 运行顺序
推荐先跑小型 smoke 流程，再跑完整 sweep。

### 1. 单个 case
作用：
- 验证 `iverilog`、`vvp`、RTL 和 testbench 都能跑通
- 检查 `RESULT,...` 日志格式是否正确

```bash
iverilog -g2012 -s tb_multiplier_compare -o /tmp/uq_single.out \
  rtl/unary_multiplier.v rtl/bsg_classical.v rtl/bsg_qassist.v tb/tb_multiplier_compare.v
vvp /tmp/uq_single.out
```

预期效果：
- 终端打印一行 `RESULT,...`
- 你能看到 `scheme`、`x`、`y`、`measurement_count`、`abs_error`、`latency_cycles` 等字段

### 2. 小型 smoke sweep
作用：
- 用较小参数网格验证整个编排流程
- 快速得到一批原始日志、解析后的 CSV 和 crossover 图

```bash
python3 scripts/run_sweep.py --config configs/smoke_grid.yaml --results-dir results/raw/smoke
python3 scripts/parse_results.py --input-glob "results/raw/smoke/*.log" --output results/raw/smoke_parsed.csv
python3 scripts/find_crossover.py --input results/raw/smoke_parsed.csv \
  --summary-output results/raw/smoke_crossover_summary.csv \
  --plot-output results/plots/smoke_crossover_boundary.png
```

预期效果：
- `results/raw/smoke/` 下生成每个 case 的 `.out`、`.log`、`.json`
- `results/raw/smoke_parsed.csv` 里有标准化实验表
- `results/raw/smoke_crossover_summary.csv` 里有 crossover summary
- `results/plots/smoke_crossover_boundary.png` 里有第一张边界图

### 3. 完整 sweep
作用：
- 使用更大的参数网格，得到更接近正式分析的数据

```bash
python3 scripts/run_sweep.py --config configs/experiment_grid.example.yaml --results-dir results/raw/full
python3 scripts/parse_results.py --input-glob "results/raw/full/*.log" --output results/raw/full_parsed.csv
python3 scripts/find_crossover.py --input results/raw/full_parsed.csv \
  --summary-output results/raw/full_crossover_summary.csv \
  --plot-output results/plots/full_crossover_boundary.png
```

预期效果：
- 获得完整 sweep 的日志、CSV 和 crossover 图
- 可以开始比较 qassist 与 best classical baseline 的总代价边界
