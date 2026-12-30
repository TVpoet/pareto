# TVpoet/pareto（简体中文说明）

[![MoonBit CI](https://github.com/TVpoet/pareto/actions/workflows/ci.yml/badge.svg)](https://github.com/TVpoet/pareto/actions/workflows/ci.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-TVpoet%2Fpareto%400.2.0-6f42c1)](https://mooncakes.io/docs/TVpoet/pareto)
[![Live Browser Studio](https://img.shields.io/badge/Live_Browser_Studio-Pareto_Studio-0ea5e9)](https://tvpoet.github.io/pareto/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://github.com/TVpoet/pareto/blob/main/LICENSE)

[English](https://github.com/TVpoet/pareto/blob/main/README.md) | [简体中文](https://github.com/TVpoet/pareto/blob/main/README_zh.md) | [可执行文档测试 (`README.mbt.md`)](https://github.com/TVpoet/pareto/blob/main/README.mbt.md) | **[打开在线浏览器交互工作室](https://tvpoet.github.io/pareto/)**

纯 **MoonBit** 编写、零外部依赖的**多目标演化优化求解器（`NSGA-II` + Ask-Tell、`MOEA/D`、`SMS-EMOA`）、Pareto 前沿在线归档、精确二维/三维/高维超体积（Hypervolume）求解、帕累托合规质量指标、经验达成函数（EAF）与工程折衷膝点决策（MCDM）基础库**。

无任何 C FFI 绑定，原生通过 `wasm`、`wasm-gc`、`js` 与 `native` 四大编译后端 Debug 及 Release 全量测试。

---

## 在线浏览器交互工作室（GitHub Pages）

零外部 CDN、纯 MoonBit 编译为 Release JS ES Module（[`cmd/studio_wasm`](https://github.com/TVpoet/pareto/blob/main/cmd/studio_wasm/README.md) → `web/pareto_engine.js`），开箱即可在浏览器实时体验全部求解器与精确超体积计算：

**[https://tvpoet.github.io/pareto/](https://tvpoet.github.io/pareto/)**

- **多目标求解器竞技场**：在 `3D TPMS Lattice`、`ZDT1–ZDT3` 与 `3D DTLZ2` 基准上实时对比运行 `NSGA-II`、`MOEA/D（Tchebycheff / PBI）` 与 `SMS-EMOA`，支持鼠标拖拽旋转三维 Pareto 前沿投影、实时超体积收敛曲线、关键指标卡片（精确 `HV`、`IGD+`、`GD+`、`R2`、`Spacing`）及膝点/TOPSIS 方案高亮。
- **自定义工程前沿评估器**：粘贴任意 2D/3D/4D 工程仿真 CSV 数据、设定各维 `max`/`min` 方向与参考点，直接在浏览器调用 MoonBit 引擎计算精确 AVL/WFG 超体积、单点独占超体积贡献度、膝点索引与 TOPSIS 排序。

---

## 核心能力模块（v0.2.0 全栈补齐）

1. **三大经典多目标演化求解器与实数编码算子（`v0.2.0` 新增）**：
   - 实数编码基础原语：确定性伪随机数 `DeterministicRng`、分层拉丁超立方采样 `latin_hypercube_sample`、模拟二进制交叉 `sbx_crossover`（Deb & Agrawal 1995）与多项式变异 `polynomial_mutation`（Deb & Goyal 1996）；
   - **`NSGA-II` 与有状态 Ask-Tell 接口**（`nsga2_optimize`、`Nsga2AskTell`）：快速非支配分层 + 拥挤度二元锦标赛与精英 `(μ + μ)` 选择，支持对接外部有限元/CFD 异步仿真闭环；
   - **`MOEA/D` 分解多目标求解器**（`moead_optimize`）：基于 Das–Dennis 单纯形权重向量与邻居协同更新，支持 `Tchebycheff`、`Pbi(theta~)`、`WeightedSum` 三种标量化分解及混合方向目标；
   - **精确超体积驱动 `SMS-EMOA`**（`smsemoa_optimize`）：稳态 `(μ + 1)` 演化框架，直接调用精确 2D/3D AVL 及高维 WFG 单点独占超体积贡献度（`least_hypervolume_contributor`）淘汰最弱解。
2. **混合方向统一建模**：所有求解器、支配判定、归档器、超体积、收敛多样性指标与选型函数均支持按维独立指定 `Minimize` 或 `Maximize`。
3. **精确超体积与独占贡献度（`M >= 1`）**：
   - 二维 `O(N log N)` 阶梯扫描（`hypervolume_2d`）；
   - 三维严格最坏 `O(N log N)` Fonseca–Paquete–López 平面扫描（`hypervolume_3d`，基于数组池化 AVL 平衡树维护二维活跃阶梯）；
   - 四维及任意高维 **WFG 递归维度切片算法**（`hypervolume`，递归至三维平面扫描加速终止），并内置独立组合容斥真值求解器（`hypervolume_inclusion_exclusion`）交叉核验；
   - 单点独占超体积贡献度（`hypervolume_contributions`）及 **SMS-EMOA 贪心容量裁剪**（`prune_by_hypervolume`）。
4. **有状态在线归档器**：
   - `ParetoArchive[T]`：支持流式增量插入、Chebyshev 数值抖动去重（`duplicate_tol`）、实时理想点/纳迪尔点追踪及按超体积贡献或动态拥挤度原地裁剪；
   - `EpsilonArchive[T]`：Laumanns `ε`-box 网格支配有界归档（防 IEEE-754 十进制 ULP 边界漂移，同盒内优选贴近理想角点解）。
5. **帕累托合规评价指标与经验达成函数**：
   - `gd`、`gd_plus`、`igd` 及满足弱帕累托合规单调性的 **`igd_plus`**（Ishibuchi 2015）；
   - 加性与乘性 **`epsilon_additive` / `epsilon_multiplicative`**、Das–Dennis 参考向量（`simplex_lattice_weights`）与 **`r2_indicator`**、均匀度 `spacing`、跨度 `maximum_spread`；
   - 跨多轮随机实验的二维经验达成函数评估与分位数前沿提取（`eaf_2d_evaluate`、`eaf_2d_quantile`）。
6. **工程多准则折衷选型（MCDM）与解析基准集**：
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

## 本地复现与四个工程领域示例

需安装官方 MoonBit 工具链（**`moonc >= v1.0.0-rc3`**）。在仓库根目录执行以下命令即可复现格式检查、零告警静态类型检查、跨四大后端（`wasm` / `wasm-gc` / `js` / `native`）Debug 与 Release **59 / 59 项单元、属性及可执行文档测试**（[`README.mbt.md`](https://github.com/TVpoet/pareto/blob/main/README.mbt.md)，合计 **472 / 472** 全部通过），以及 4 个完整可运行工程示例：

```bash
moon fmt --check
moon check --deny-warn
moon test --target all
moon test --target all --release

# 示例 1：多孔 TPMS 晶格超材料（Gyroid/Diamond/Primitive/I-WP）刚度-密度-峰值应力三维归档与膝点选型
moon run cmd/tpms_lattice_design

# 示例 2：动力电池液冷板四维目标（峰值温升、温差、泵功、质量）ε-box 归档与双求解器 WFG-HV / IGD+ 对比
moon run cmd/battery_coldplate

# 示例 3：多轮随机演化投资组合的预期收益-尾部 CVaR 风险二维经验达成曲面（15% / 50% / 100% EAF）分析
moon run cmd/portfolio_eaf

# 示例 4：NSGA-II、MOEA/D（Tchebycheff / PBI）与 SMS-EMOA 在 ZDT1 / 3D DTLZ2 上的同台基准评测
moon run cmd/solver_benchmark

# 重新编译浏览器交互工作室的 MoonBit JS Release 引擎
moon build --target js --release cmd/studio_wasm
```

## 开源许可

本项目基于 [MIT License](https://github.com/TVpoet/pareto/blob/main/LICENSE) 开源发布。
