# Verilog 实验蓝图

## 目标
构建一个最小但有说服力的实验，用于比较：
`Q-BSG` 与 classical unary bitstream generation 在 unary multiplication 场景下、受相关性约束时的表现差异。

unary multiplier 本体刻意保持简单。
真正要比较的是两路输入 bitstream 的生成方式，以及相关性如何影响精度与总代价。

## V1 固定假设
- datapath 实现采用 Verilog-first。
- 分析与 sweep 编排采用 Python。
- `Q-BSG` 被抽象为 measured-randomness service。
- 暂不纳入真实量子电路、真实 backend 和设备标定细节。
- 第一阶段只针对 unary multiplier。
- area 和 energy 先采用代理指标，而不是综合后签核级数字。

## 仓库结构
- `AGENTS.md`
- `rtl/unary_multiplier.v`
- `rtl/bsg_classical.v`
- `rtl/bsg_qassist.v`
- `tb/tb_multiplier_compare.v`
- `scripts/run_sweep.py`
- `scripts/parse_results.py`
- `scripts/find_crossover.py`
- `configs/experiment_grid.example.yaml`
- `results/raw/`
- `results/plots/`

## 模块规格

### 1. `rtl/unary_multiplier.v`
作用：
- 接收两路 unary 输入流 `a_bit` 与 `b_bit`
- 在读入阶段累积乘积
- 在写出阶段输出结果 bitstream

建议接口：
```verilog
module unary_multiplier #(
    parameter COUNT_WIDTH = 8
) (
    input  wire clk,
    input  wire rst_n,
    input  wire en,
    input  wire read_or_write,
    input  wire a_bit,
    input  wire b_bit,
    output reg  dout,
    output reg  carry_flag,
    output reg [COUNT_WIDTH-1:0] count
);
```

行为定义：
- reset 时清零 `count`、`dout` 和 `carry_flag`
- 读入阶段：
  - `dout <= 0`
  - 如果 `a_bit && b_bit`，则 `count` 加一
  - `carry_flag` 只用于可选的溢出提示
- 写出阶段：
  - 如果 `count != 0`，输出 `dout = 1`，同时 `count` 减一
  - 否则输出 `dout = 0`

备注：
- 接口尽量贴近你现有 unary adder 的风格
- 仿真时应暴露 `count` 以便观察内部状态

### 2. `rtl/bsg_classical.v`
作用：
- 使用经典随机源为目标标量值生成 unary bitstream
- 支持显式相关性控制，用于基线实验

建议接口：
```verilog
module bsg_classical #(
    parameter VALUE_WIDTH = 8,
    parameter RNG_WIDTH   = 8
) (
    input  wire clk,
    input  wire rst_n,
    input  wire en,
    input  wire [VALUE_WIDTH-1:0] target_value,
    input  wire [1:0] corr_mode,
    input  wire [RNG_WIDTH-1:0] shared_rand,
    input  wire [RNG_WIDTH-1:0] local_rand,
    output reg  bit_out
);
```

`corr_mode` 含义：
- `0`：完全共享随机源
- `1`：完全独立本地随机源
- `2`：部分共享或混合模式
- `3`：保留

行为定义：
- 根据 `corr_mode` 选择随机值来源
- 将所选随机值与 `target_value` 进行比较
- 按所定义的 unary 编码规则输出一个 bit
- 同一个模块可实例化两次，分别生成 `A` 与 `B`

### 3. `rtl/bsg_qassist.v`
作用：
- 将量子辅助生成器抽象为一个具备可控去相关能力、且测量成本显式可见的随机源

建议接口：
```verilog
module bsg_qassist #(
    parameter VALUE_WIDTH = 8,
    parameter RNG_WIDTH   = 8,
    parameter BUDGET_WIDTH = 16
) (
    input  wire clk,
    input  wire rst_n,
    input  wire en,
    input  wire [VALUE_WIDTH-1:0] target_value,
    input  wire [BUDGET_WIDTH-1:0] measurement_budget,
    input  wire [7:0] q_refresh_period,
    input  wire [7:0] decorrelation_strength,
    input  wire [RNG_WIDTH-1:0] fallback_rand,
    input  wire [RNG_WIDTH-1:0] qsample_rand,
    output reg  bit_out,
    output reg  measurement_fire
);
```

行为定义：
- 当 budget 允许且刷新事件到来时，优先使用 `qsample_rand`
- 否则退回使用 `fallback_rand`
- `decorrelation_strength` 控制量子样本打散源复用的强度
- 每消耗一次量子测量，`measurement_fire` 拉高一个脉冲

重要规则：
- 模块必须暴露测量使用情况，使 testbench 能够显式统计 measurement cost

### 4. `tb/tb_multiplier_compare.v`
作用：
- 提供一个统一的实验驱动环境，用来比较 classical 路径与 Q-assisted 路径

职责：
- 为 `A` 和 `B` 各实例化一个 generator
- 实例化 unary multiplier
- 在读入阶段运行 `STREAM_LENGTH` 个周期
- 在写出阶段持续运行，直到 `count` 清空或达到最大周期限制
- 在 testbench 内部或后处理阶段统计输出 1 的数量并计算 unary estimate
- 每个实验 case 打印一行机器可解析的结果

建议的顶层参数或 define：
- `STREAM_LENGTH`
- `X_VALUE`
- `Y_VALUE`
- `GEN_MODE`
- `CORR_MODE`
- `MEASUREMENT_BUDGET`
- `Q_REFRESH_PERIOD`
- `DECORRELATION_STRENGTH`
- `AREA_PROXY`
- `ENERGY_PROXY_BASE`
- `MEASUREMENT_ENERGY_PROXY`

每条结果日志必须包含：
- `scheme`
- `x_value`
- `y_value`
- `stream_length`
- `corr_mode`
- `measurement_budget`
- `measurement_count`
- `product_true`
- `product_est`
- `abs_error`
- `mse_term`
- `latency_cycles`
- `area_proxy`
- `energy_proxy`

推荐日志格式：
```text
RESULT,scheme=qassist,x=64,y=96,stream_length=256,corr_mode=2,measurement_budget=32,measurement_count=28,product_true=0.375000,product_est=0.390625,abs_error=0.015625,mse_term=0.000244,latency_cycles=514,area_proxy=12.0,energy_proxy=41.5
```

## 脚本规格

### 5. `scripts/run_sweep.py`
职责：
- 读取 YAML 实验参数网格
- 展开参数组合
- 对每个 case 调用仿真器
- 将原始文本日志保存到 `results/raw/`

输入应包括：
- 仿真器名称
- RTL 文件列表
- testbench 名称
- sweep 参数网格

输出应包括：
- 每次运行对应一份原始日志
- 如果方便，可附带一份合并的运行索引文件

### 6. `scripts/parse_results.py`
职责：
- 解析原始日志中的 `RESULT,...` 行
- 输出标准化 CSV

CSV 必备列：
- `scheme`
- `x_value`
- `y_value`
- `stream_length`
- `corr_mode`
- `measurement_budget`
- `measurement_count`
- `product_true`
- `product_est`
- `abs_error`
- `mse_term`
- `latency_cycles`
- `area_proxy`
- `energy_proxy`

如果可能，应补充派生列：
- `measurement_cost`
- `total_cost`
- `wins_against_classical`

### 7. `scripts/find_crossover.py`
职责：
- 读取标准化 CSV
- 根据可配置权重计算总代价
- 找出 `qassist` 开始优于 `classical` 的边界
- 输出一份总结 CSV 和一张或多张图

配置输入：
- `alpha`
- `beta`
- `gamma`
- `delta`
- 可选的 `stream_length` 过滤条件或误差阈值

输出：
- `results/plots/crossover_boundary.png`
- `results/raw/crossover_summary.csv`

## 示例配置结构
示例 YAML 至少应包含：
- 仿真器选择
- RTL 文件列表
- testbench 顶层模块
- stream length 与输入值的 sweep 列表
- proxy 权重系数
- qassist 相关参数

## 里程碑

### 里程碑 1
- 实现 `unary_multiplier.v`
- 实现 `bsg_classical.v`
- 实现仅 classical 的 testbench
- 复现实验：共享随机源与独立随机源对精度的影响

成功标准：
- 相关性能够明显改变 multiplier 的误差表现

### 里程碑 2
- 实现 `bsg_qassist.v`
- 加入显式 measurement 计数
- 比较 classical 与 qassist

成功标准：
- 存在一片参数区域，使 qassist 的误差改善足够显著、值得进一步分析

### 里程碑 3
- 增加 Python sweep 和 crossover 脚本
- 产出至少一张 crossover 图

成功标准：
- 在明确假设下，我们能够清楚说明 qassist 何时值得使用

## 延后扩展
如果 multiplier 实验结果足够好，再扩展到：
- unary MAC
- temporal unary baseline
- binary approximate baseline

在 unary multiplier 实验还没有干净、可复现之前，不要提前实现这些扩展。
