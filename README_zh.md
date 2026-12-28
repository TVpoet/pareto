# TVpoet/pareto（简体中文说明）

[![MoonBit CI](https://github.com/TVpoet/pareto/actions/workflows/ci.yml/badge.svg)](https://github.com/TVpoet/pareto/actions/workflows/ci.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-TVpoet%2Fpareto%400.1.1-6f42c1)](https://mooncakes.io/docs/TVpoet/pareto)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://github.com/TVpoet/pareto/blob/main/LICENSE)

[English](https://github.com/TVpoet/pareto/blob/main/README.md) | [简体中文](https://github.com/TVpoet/pareto/blob/main/README_zh.md)

纯 **MoonBit** 编写、零外部依赖的**多目标 Pareto 前沿在线归档、精确二维/三维/高维超体积（Hypervolume）求解、帕累托合规质量指标、经验达成函数（EAF）与工程折衷膝点决策（MCDM）基础库**。

无任何 C FFI 绑定，原生兼容 `wasm`、`wasm-gc`、`js` 与 `native` 全编译后端。

---

## 研发背景与生态边界

在结构轻量化设计、热流微通道寻优与资源配置问题中，工程目标往往达到三维至五维且优化方向混合（例如同时最大化等效弹性模量、最小化相对密度与局部峰值应力）。检索 `mooncakes.io` 现有包可见，`moonScienceCore/bayes` 与 `moonopt/bo` 仅包含二维 `hypervolume_2d` 与基础无状态非支配过滤，目标数 `M >= 3` 时缺乏精确超体积、单点超体积独占贡献度、弱帕累托合规指标集（`IGD+` / `GD+` / `Epsilon` / `R2`）、有界在线归档器及折衷选型工具。

`TVpoet/pareto` 聚焦补齐这一多目标评价与决策底座：

1. **混合方向统一建模**：所有支配判定、归档器、超体积、收敛多样性指标与选型函数均支持按维独立指定 `Minimize` 或 `Maximize`。
2. **精确超体积与独占贡献度（`M >= 1`）**：
   - 二维 `O(N log N)` 阶梯扫描（`hypervolume_2d`）；
   - 三维严格最坏 `O(N log N)` Fonseca–Paquete–López 平面扫描（`hypervolume_3d`，基于数组池化 AVL 平衡树维护二维活跃阶梯）；
   - 四维及任意高维 **WFG 递归维度切片算法**（`hypervolume`，递归至三维平面扫描加速终止），并内置独立组合容斥真值求解器（`hypervolume_inclusion_exclusion`）交叉核验；
   - 单点独占超体积贡献度（`hypervolume_contributions`，完整处理次层被支配解遮蔽效应与重复点零贡献边界）及 **SMS-EMOA 贪心容量裁剪**（`prune_by_hypervolume`）。
3. **有状态在线归档器**：
   - `ParetoArchive[T]`：支持流式增量插入、Chebyshev 数值抖动去重（`duplicate_tol`）、实时理想点/纳迪尔点追踪及按超体积贡献或动态拥挤度原地裁剪；
   - `EpsilonArchive[T]`：Laumanns `ε`-box 网格支配有界归档（修正 IEEE-754 十进制浮点如 `0.3 / 0.1` 的边界 ULP 向下取整漂移，并在同盒内优选贴近理想角点的候选解）。
4. **帕累托合规评价指标与经验达成函数**：
   - `gd`、`gd_plus`、`igd` 及满足弱帕累托合规单调性的 **`igd_plus`**（Ishibuchi 2015）；
   - 加性与乘性 **`epsilon_additive` / `epsilon_multiplicative`**、Das–Dennis 单纯形参考向量（`simplex_lattice_weights`）与 **`r2_indicator`**、均匀度 `spacing`、跨度 `maximum_spread`；
   - 跨多轮随机实验的二维经验达成概率评估与分位数前沿提取（`eaf_2d_evaluate` 复杂度 `O(K log K + |Q| K)`，`eaf_2d_quantile` 复杂度 `O(K log K + U R log R)`，其中 `K` 为 `R` 轮总点数、`U <= K` 为去重前沿横坐标数）。
5. **工程多准则折衷选型（MCDM）与解析基准集**：
   - 极值锚点超平面法向最大凸出 **膝点检测**（`knee_point_index`、`knee_scores`）；
   - 平移与量纲缩放不变的 **`topsis_scores` / `topsis_rank` / `topsis_best`**、加权乌托邦距离 `utopia_nadir_compromise`、Wierzbicki 增广成就标量化函数 `asf_select`；
   - `ZDT1–ZDT3` 与 `DTLZ1–DTLZ2` 标准测试函数及解析真实前沿采样器。

---

## 安装与引用

```bash
moon add TVpoet/pareto
```

在调用包的 `moon.pkg` 中声明依赖：

```text
import {
  "TVpoet/pareto" @pareto,
}
```

---

## 本地复现与三个工程领域示例

在仓库根目录执行以下命令即可复现零告警类型检查、构建、跨后端 39 项单元及千点随机退化对拍测试，以及 3 个完整可运行工程示例：

```bash
moon check --deny-warn
moon build
moon test --target wasm
moon test --target wasm-gc
moon test --target js

# 示例 1：多孔 TPMS 晶格超材料（Gyroid/Diamond/Primitive/I-WP）刚度-密度-峰值应力三维归档与膝点选型
moon run cmd/tpms_lattice_design

# 示例 2：动力电池液冷板四维目标（峰值温升、温差、泵功、质量）ε-box 归档与双求解器 WFG-HV / IGD+ 对比
moon run cmd/battery_coldplate

# 示例 3：多轮随机演化投资组合的预期收益-尾部 CVaR 风险二维经验达成曲面（15% / 50% / 100% EAF）分析
moon run cmd/portfolio_eaf
```

## 开源许可

本项目基于 [MIT License](https://github.com/TVpoet/pareto/blob/main/LICENSE) 开源发布。
