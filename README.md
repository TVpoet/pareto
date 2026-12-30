# TVpoet/pareto

[![MoonBit CI](https://github.com/TVpoet/pareto/actions/workflows/ci.yml/badge.svg)](https://github.com/TVpoet/pareto/actions/workflows/ci.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-TVpoet%2Fpareto%400.2.0-6f42c1)](https://mooncakes.io/docs/TVpoet/pareto)
[![Live Browser Studio](https://img.shields.io/badge/Live_Browser_Studio-Pareto_Studio-0ea5e9)](https://tvpoet.github.io/pareto/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://github.com/TVpoet/pareto/blob/main/LICENSE)

[English](https://github.com/TVpoet/pareto/blob/main/README.md) | [简体中文](https://github.com/TVpoet/pareto/blob/main/README_zh.md) | [Runnable Doc-Tests (`README.mbt.md`)](https://github.com/TVpoet/pareto/blob/main/README.mbt.md) | **[Launch Live Browser Studio](https://tvpoet.github.io/pareto/)**

A zero-dependency, pure **MoonBit** library for **multi-objective evolutionary optimization (`NSGA-II` + Ask-Tell, `MOEA/D`, `SMS-EMOA`), Pareto archive maintenance, exact 2D/3D/M-D hypervolume computation, Pareto-compliant quality indicators, empirical attainment analysis, and multi-criteria compromise decision making (MCDM)**.

Compatible across all four MoonBit compilation backends (`wasm`, `wasm-gc`, `js`, `native`) in both Debug and Release modes with zero FFI dependencies.

---

## Live Interactive Browser Studio

Try `TVpoet/pareto` directly in your browser — compiled from pure MoonBit to release JavaScript (`cmd/studio_wasm` -> `web/pareto_engine.js`) with zero external CDNs:

**[https://tvpoet.github.io/pareto/](https://tvpoet.github.io/pareto/)**

- **Multi-Objective Solver Arena**: Run `NSGA-II`, `MOEA/D (Tchebycheff & PBI)`, and `SMS-EMOA` side-by-side on `3D TPMS Lattice`, `ZDT1–ZDT3`, and `3D DTLZ2`, with an interactive mouse-draggable 3D Pareto projection, live Hypervolume convergence curves, KPI cards (`Exact HV`, `IGD+`, `GD+`, `R2`, `Spacing`), and highlighted Knee-Point / TOPSIS picks.
- **Custom Front Evaluator**: Paste arbitrary 2D/3D/4D engineering CSV data with custom `max`/`min` senses and reference points to compute exact AVL/WFG Hypervolume, exclusive single-point HV contributions, Knee-Point index, and TOPSIS rankings directly in MoonBit.

---

## Motivation & Ecosystem Scope

Engineering design optimization routinely involves **three or more conflicting objectives** with mixed maximization/minimization senses (e.g., maximizing effective stiffness while minimizing structural mass and peak von Mises stress).

`TVpoet/pareto` provides a complete, self-contained multi-objective optimization, evaluation, and decision-making stack in pure MoonBit:

- **Three Complete Multi-Objective Evolutionary Solvers (`v0.2.0`)**:
  - **Real-Coded Evolutionary Primitives**: Deterministic `DeterministicRng`, stratified `latin_hypercube_sample`, Deb & Agrawal `sbx_crossover`, and Deb & Goyal `polynomial_mutation` with strict box-bound clamping;
  - **`NSGA-II` + Stateful Ask-Tell (`nsga2_optimize`, `Nsga2AskTell`)**: Fast non-dominated sorting + crowding distance binary tournament and elitist `(μ + μ)` selection, plus an Ask-Tell interface for external FEA/CFD/simulation loops;
  - **`MOEA/D` (`moead_optimize`)**: Decomposition along structured Das–Dennis simplex weight vectors with `Tchebycheff`, `Pbi(theta~)`, and `WeightedSum` scalarization, live ideal-vector tracking, and mixed `Minimize`/`Maximize` support;
  - **Exact-HV `SMS-EMOA` (`smsemoa_optimize`)**: Steady-state `(μ + 1)` selection directly driven by exact 2D/3D AVL and M-D WFG exclusive hypervolume contributions (`least_hypervolume_contributor`).
- **Mixed-Direction Canonical Modeling**: Per-objective `Minimize` / `Maximize` configuration across every solver, dominance test, archive, indicator, and selector.
- **Exact Hypervolume & Exclusive Contributions (`M >= 1`)**:
  - `O(N log N)` 2D staircase sweep (`hypervolume_2d`);
  - Strict worst-case `O(N log N)` 3D Fonseca–Paquete–López plane sweep backed by an arena-allocated AVL active staircase tree (`hypervolume_3d`);
  - General `M`-dimensional exact **WFG dimension-slicing recursion** (`hypervolume`) terminating at 3D sweeps, verified against an exact combinatorial inclusion–exclusion oracle (`hypervolume_inclusion_exclusion`);
  - Exact single-point **exclusive hypervolume contributions** (`hypervolume_contributions`) and greedy **SMS-EMOA archive pruning** (`prune_by_hypervolume`).
- **Stateful Online Archives**:
  - Incremental non-dominated `ParetoArchive[T]` with configurable Chebyshev jitter suppression (`duplicate_tol`), live ideal/nadir tracking, and in-place hypervolume or dynamic crowding pruning;
  - Bounded-cardinality Laumanns `EpsilonArchive[T]` (`ε`-box dominance grid with IEEE-754 decimal boundary ULP protection and intra-box corner-proximity refinement).
- **Pareto-Compliant Quality Indicators & EAF**:
  - `gd`, `gd_plus`, `igd`, and weakly Pareto-compliant **`igd_plus`** (Ishibuchi et al., 2015);
  - Additive and multiplicative **`epsilon_additive` / `epsilon_multiplicative`** indicators (Zitzler et al., 2003);
  - Structured Das–Dennis simplex reference directions (`simplex_lattice_weights`) and **`r2_indicator`**;
  - Schott **`spacing`** uniformity, Zitzler **`maximum_spread`**, and exact 2D **Empirical Attainment Function (`eaf_2d_evaluate`, `eaf_2d_quantile`)** across stochastic runs.
- **Engineering Compromise Decision Making (MCDM) & Benchmarks**:
  - Extreme-hyperplane normal convex-bulge **Knee-Point Detection** (`knee_point_index`, `knee_scores`);
  - Shift- and scale-invariant **`topsis_scores` / `topsis_rank` / `topsis_best`**;
  - Weighted **`utopia_nadir_compromise`** and Wierzbicki's Augmented **Achievement Scalarizing Function (`asf_select`)**;
  - Analytical **`ZDT1–ZDT3`** and **`DTLZ1–DTLZ2`** benchmark evaluators and true Pareto front samplers.

---

## Installation

Add `TVpoet/pareto` to your MoonBit module:

```bash
moon add TVpoet/pareto
```

Then import it in your package's `moon.pkg`:

```text
import {
  "TVpoet/pareto" @pareto,
}
```

---

## Quick Start

### 1. 3D Mixed-Direction Archive, Exact AVL Hypervolume & Knee Selection

```moonbit
fn archive_example() -> Unit raise @pareto.ParetoError {
  // Maximize stiffness (GPa), minimize mass (kg), minimize peak stress (MPa)
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let archive : @pareto.ParetoArchive[String] = @pareto.ParetoArchive::new(
    3,
    directions=dirs,
  )
  let _ = archive.insert([200.0, 1.00, 180.0], "diamond_dense")
  let _ = archive.insert([100.0, 0.20, 260.0], "primitive_light")
  let _ = archive.insert([120.0, 0.85, 80.0], "iwp_low_stress")
  let _ = archive.insert([182.0, 0.34, 105.0], "gyroid_graded")
  let _ = archive.insert([150.0, 0.55, 165.0], "dominated_trial") // rejected

  let front = archive.objectives_matrix()
  let hv3 = @pareto.hypervolume_3d(front, [50.0, 1.20, 300.0], directions=dirs)
  let knee = @pareto.knee_point_index(front, directions=dirs)
  println("Archive size = \{archive.len()}, 3D HV = \{hv3}, knee index = \{knee}")
}
```

### 2. Solving with NSGA-II, MOEA/D, or SMS-EMOA

```moonbit
fn solver_example() -> Unit raise @pareto.ParetoError {
  let bounds = @pareto.Bounds::new(Array::make(6, 0.0), Array::make(6, 1.0))

  // NSGA-II (or use Nsga2AskTell for external simulation loops)
  let nsga_cfg = @pareto.Nsga2Config::default(6, population_size=32, generations=40)
  let nsga_res = @pareto.nsga2_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    nsga_cfg,
    hv_ref_point=[1.1, 1.1],
  )

  // MOEA/D (Tchebycheff / PBI / WeightedSum)
  let moead_cfg = @pareto.MoeadConfig::default(
    6,
    2,
    29,
    generations=40,
    decomposition=@pareto.Tchebycheff,
  )
  let moead_res = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    moead_cfg,
    hv_ref_point=[1.1, 1.1],
  )

  // Steady-state exact-HV SMS-EMOA
  let sms_cfg = @pareto.SmsEmoaConfig::default(
    6,
    [1.1, 1.1],
    population_size=24,
    generations=30,
  )
  let sms_res = @pareto.smsemoa_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    sms_cfg,
  )
  println(
    "Front sizes: NSGA-II=\{nsga_res.pareto_solutions.length()}, MOEA/D=\{moead_res.pareto_solutions.length()}, SMS-EMOA=\{sms_res.pareto_solutions.length()}",
  )
}
```

All quick-start snippets are continuously compiled and executed as runnable doc-tests in [`README.mbt.md`](https://github.com/TVpoet/pareto/blob/main/README.mbt.md).

---

## Module Architecture & Complexity Summary

| File | Core Exports | Time Complexity (Front Size `N`, Objectives `M`) |
|---|---|---|
| [`types.mbt`](https://github.com/TVpoet/pareto/blob/main/types.mbt), [`dominance.mbt`](https://github.com/TVpoet/pareto/blob/main/dominance.mbt) | `Direction`, `Candidate`, `compare_dominance`, `dominates`, `epsilon_dominates`, `epsilon_box_index` | `O(M)` per comparison |
| [`ndsort.mbt`](https://github.com/TVpoet/pareto/blob/main/ndsort.mbt), [`crowding.mbt`](https://github.com/TVpoet/pareto/blob/main/crowding.mbt) | `pareto_front_indices`, `pareto_front`, `non_dominated_sort`, `crowding_distance` | `O(N log N)` 2D front; `O(M N^2)` full layered sort; `O(M N log N)` crowding |
| [`archive.mbt`](https://github.com/TVpoet/pareto/blob/main/archive.mbt), [`epsilon_archive.mbt`](https://github.com/TVpoet/pareto/blob/main/epsilon_archive.mbt) | `ParetoArchive`, `EpsilonArchive` | `O(M |A|)` per online insertion (`|A|` bounded by `ε`-boxes in `EpsilonArchive`) |
| [`hv_exact.mbt`](https://github.com/TVpoet/pareto/blob/main/hv_exact.mbt), [`hv_wfg.mbt`](https://github.com/TVpoet/pareto/blob/main/hv_wfg.mbt) | `hypervolume_2d`, `hypervolume_3d`, `hypervolume`, `hypervolume_inclusion_exclusion` | Strict worst-case `O(N log N)` in 2D/3D (AVL active staircase); exact WFG slicing terminating at 3D sweeps for `M >= 4` |
| [`hv_contrib.mbt`](https://github.com/TVpoet/pareto/blob/main/hv_contrib.mbt), [`pruning.mbt`](https://github.com/TVpoet/pareto/blob/main/pruning.mbt) | `hypervolume_contributions`, `least_hypervolume_contributor`, `prune_by_hypervolume`, `prune_by_crowding` | `O(N log N)` 2D front contributions; exact WFG `limitSet` for general `M` |
| [`indicators.mbt`](https://github.com/TVpoet/pareto/blob/main/indicators.mbt) | `gd`, `gd_plus`, `igd`, `igd_plus`, `epsilon_additive`, `epsilon_multiplicative`, `spacing`, `maximum_spread` | `O(M |A| |R|)` reference indicators; `O(M |A|^2)` `spacing`; `O(M |A|)` `maximum_spread` |
| [`weights.mbt`](https://github.com/TVpoet/pareto/blob/main/weights.mbt), [`r2_eaf.mbt`](https://github.com/TVpoet/pareto/blob/main/r2_eaf.mbt) | `simplex_lattice_weights`, `r2_indicator`, `eaf_2d_evaluate`, `eaf_2d_quantile` | `O(M |A| |W|)` for `R2`; `O(K log K + |Q| K)` for `eaf_2d_evaluate`; `O(K log K + U R log R)` for `eaf_2d_quantile` |
| [`mcdm.mbt`](https://github.com/TVpoet/pareto/blob/main/mcdm.mbt) | `knee_scores`, `knee_point_index`, `topsis_scores`, `topsis_rank`, `utopia_nadir_compromise`, `asf_select` | `O(M^3 + M N)` knee hyperplane normal; `O(M N + N log N)` TOPSIS ranking |
| [`solver_types.mbt`](https://github.com/TVpoet/pareto/blob/main/solver_types.mbt), [`nsga2.mbt`](https://github.com/TVpoet/pareto/blob/main/nsga2.mbt) | `Bounds`, `Solution`, `OptimizationResult`, `DeterministicRng`, `latin_hypercube_sample`, `sbx_crossover`, `polynomial_mutation`, `Nsga2Config`, `nsga2_optimize`, `Nsga2AskTell` | `O(M N^2)` per NSGA-II generation (`N = population_size`) |
| [`moead.mbt`](https://github.com/TVpoet/pareto/blob/main/moead.mbt), [`smsemoa.mbt`](https://github.com/TVpoet/pareto/blob/main/smsemoa.mbt) | `DecompositionMethod`, `MoeadConfig`, `moead_optimize`, `SmsEmoaConfig`, `smsemoa_optimize` | `O(N T M)` per MOEA/D generation (`T = neighbor_size`); `O(N (M N^2 + HV(N)))` per SMS-EMOA generation |
| [`benchmarks.mbt`](https://github.com/TVpoet/pareto/blob/main/benchmarks.mbt) | `zdt1_*`, `zdt2_*`, `zdt3_*`, `dtlz1_*`, `dtlz2_*` | `O(D)` per evaluation |
| [`cmd/studio_wasm`](https://github.com/TVpoet/pareto/blob/main/cmd/studio_wasm/README.md) | `run_benchmark`, `evaluate_custom_front` (ES module JS/Wasm bridge powering [`web/`](https://github.com/TVpoet/pareto/blob/main/web/index.html)) | Pure target-agnostic MoonBit compiled to release JS ESM |

---

## Reproducible Verification & Engineering Examples

Requires the official `moon` toolchain (**`moonc >= v1.0.0-rc3`**). From the repository root:

```bash
# 1. Strict formatting, zero-warning check, and all 59 unit, property-based & runnable
#    doc-tests across ALL 4 targets (wasm, wasm-gc, js, native) in Debug & Release (472/472)
moon fmt --check
moon check --deny-warn
moon test --target all
moon test --target all --release

# 2. Example 1: 3D Porous TPMS Lattice Metamaterial Pareto Pruning & Knee Selection
moon run cmd/tpms_lattice_design

# 3. Example 2: 4D EV Battery Cold-Plate Epsilon Archive & IGD+ / WFG-HV Solver Comparison
moon run cmd/battery_coldplate

# 4. Example 3: Multi-Run Stochastic Portfolio 2D Empirical Attainment Function (EAF)
moon run cmd/portfolio_eaf

# 5. Example 4: Side-by-Side NSGA-II, MOEA/D (Tchebycheff & PBI) & SMS-EMOA Benchmark
moon run cmd/solver_benchmark

# 6. Rebuild the Live Browser Studio MoonBit JS engine locally
moon build --target js --release cmd/studio_wasm
```

---

## References

1. Fonseca, C. M., Paquete, L., & López-Ibáñez, M. (2006). *An improved dimension-sweep algorithm for the hypervolume indicator*. IEEE CEC, 1157–1163.
2. While, L., Bradstreet, L., & Barone, L. (2012). *A fast way of calculating exact hypervolumes*. IEEE Transactions on Evolutionary Computation, 16(1), 86–95.
3. Laumanns, M., Thiele, L., Deb, K., & Zitzler, E. (2002). *Combining convergence and diversity in evolutionary multiobjective optimization*. Evolutionary Computation, 10(3), 263–282.
4. Ishibuchi, H., Masuda, H., Tanigaki, Y., & Nojima, Y. (2015). *Modified distance calculation in generational distance and inverted generational distance*. EMO 2015, LNCS 9019, 110–125.
5. Zitzler, E., Thiele, L., Laumanns, M., Fonseca, C. M., & da Fonseca, V. G. (2003). *Performance assessment of multiobjective optimizers: An analysis and review*. IEEE TEVC, 7(2), 117–132.
6. Grunert da Fonseca, V., Fonseca, C. M., & Hall, A. O. (2001). *Inferential performance assessment of stochastic optimisers and the attainment function*. EMO 2001, LNCS 1993, 213–225.
7. Deb, K., Pratap, A., Agarwal, S., & Meyarivan, T. (2002). *A fast and elitist multiobjective genetic algorithm: NSGA-II*. IEEE Transactions on Evolutionary Computation, 6(2), 182–197.
8. Zhang, Q., & Li, H. (2007). *MOEA/D: A multiobjective evolutionary algorithm based on decomposition*. IEEE Transactions on Evolutionary Computation, 11(6), 712–731.
9. Beume, N., Naujoks, B., & Emmerich, M. (2007). *SMS-EMOA: Multiobjective selection based on dominated hypervolume*. European Journal of Operational Research, 181(3), 1653–1669.
10. Deb, K., & Agrawal, R. B. (1995). *Simulated binary crossover for continuous search space*. Complex Systems, 9(2), 115–148.

## License

Released under the [MIT License](https://github.com/TVpoet/pareto/blob/main/LICENSE).
