# TVpoet/pareto

[![MoonBit CI](https://github.com/TVpoet/pareto/actions/workflows/ci.yml/badge.svg)](https://github.com/TVpoet/pareto/actions/workflows/ci.yml)
[![mooncakes.io](https://img.shields.io/badge/mooncakes.io-TVpoet%2Fpareto%400.1.1-6f42c1)](https://mooncakes.io/docs/TVpoet/pareto)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://github.com/TVpoet/pareto/blob/main/LICENSE)

[English](https://github.com/TVpoet/pareto/blob/main/README.md) | [简体中文](https://github.com/TVpoet/pareto/blob/main/README_zh.md)

A zero-dependency, pure **MoonBit** library for **multi-objective Pareto archive maintenance, exact 2D/3D/M-D hypervolume computation, Pareto-compliant quality indicators, empirical attainment analysis, and multi-criteria compromise decision making (MCDM)**.

Compatible across all MoonBit compilation backends (`wasm`, `wasm-gc`, `js`, `native`) with zero FFI dependencies.

---

## Motivation & Ecosystem Scope

While existing scientific computing libraries on `mooncakes.io` (such as `moonScienceCore/bayes` and `moonopt/bo`) include basic `NSGA-II` loops and 2D hypervolume helpers (`hypervolume_2d`), engineering design problems regularly involve **three or more conflicting objectives** with mixed maximization/minimization senses (for example, maximizing effective stiffness while minimizing structural mass and peak von Mises stress).

`TVpoet/pareto` fills the missing multi-objective evaluation and decision-making layer in the MoonBit ecosystem:

- **Mixed-Direction Canonical Modeling**: Per-objective `Minimize` / `Maximize` configuration across every dominance test, archive, indicator, and selector.
- **Exact Hypervolume & Exclusive Contributions (`M >= 1`)**:
  - `O(N log N)` 2D staircase sweep (`hypervolume_2d`);
  - Strict worst-case `O(N log N)` 3D Fonseca–Paquete–López plane sweep backed by an arena-allocated AVL active staircase tree (`hypervolume_3d`);
  - General `M`-dimensional exact **WFG dimension-slicing recursion** (`hypervolume`) terminating at 3D sweeps, verified against an exact combinatorial inclusion–exclusion oracle (`hypervolume_inclusion_exclusion`);
  - Exact single-point **exclusive hypervolume contributions** (`hypervolume_contributions`) and greedy **SMS-EMOA archive pruning** (`prune_by_hypervolume`).
- **Stateful Online Archives**:
  - Incremental non-dominated `ParetoArchive[T]` with configurable Chebyshev jitter suppression (`duplicate_tol`), live ideal/nadir tracking, and in-place hypervolume or dynamic crowding pruning;
  - Bounded-cardinality Laumanns `EpsilonArchive[T]` (`ε`-box dominance grid with IEEE-754 decimal boundary ULP protection and intra-box corner-proximity refinement).
- **Pareto-Compliant Quality Indicators**:
  - `gd`, `gd_plus`, `igd`, and weakly Pareto-compliant **`igd_plus`** (Ishibuchi et al., 2015);
  - Additive and multiplicative **`epsilon_additive` / `epsilon_multiplicative`** indicators (Zitzler et al., 2003);
  - Structured Das–Dennis simplex reference directions (`simplex_lattice_weights`) and **`r2_indicator`**;
  - Schott **`spacing`** uniformity, Zitzler **`maximum_spread`**, and exact 2D **Empirical Attainment Function (`eaf_2d_evaluate`, `eaf_2d_quantile`)** across stochastic runs.
- **Engineering Compromise Decision Making (MCDM)**:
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

```moonbit
fn example() -> Unit raise @pareto.ParetoError {
  // Maximize stiffness (GPa), minimize mass (kg), minimize peak stress (MPa)
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let archive : @pareto.ParetoArchive[String] = @pareto.ParetoArchive::new(
    3,
    directions=dirs,
  )
  let _ = archive.insert([185.0, 0.34, 105.0], "gyroid_graded")
  let _ = archive.insert([200.0, 0.95, 175.0], "diamond_dense")
  let _ = archive.insert([115.0, 0.22, 240.0], "primitive_light")
  let _ = archive.insert([160.0, 0.50, 190.0], "dominated_trial") // automatically rejected

  let front = archive.objectives_matrix()
  let hv3 = @pareto.hypervolume_3d(front, [50.0, 1.20, 300.0], directions=dirs)
  let knee = @pareto.knee_point_index(front, directions=dirs)
  println("Archive size = \{archive.len()}, 3D HV = \{hv3}, knee index = \{knee}")
}
```

---

## Module Architecture & Complexity Summary

| File | Core Exports | Time Complexity (Front Size `N`, Objectives `M`) |
|---|---|---|
| `types.mbt`, `dominance.mbt` | `Direction`, `Candidate`, `compare_dominance`, `dominates`, `epsilon_dominates`, `epsilon_box_index` | `O(M)` per comparison |
| `ndsort.mbt`, `crowding.mbt` | `pareto_front_indices`, `pareto_front`, `non_dominated_sort`, `crowding_distance` | `O(N log N)` 2D front; `O(M N^2)` full layered sort; `O(M N log N)` crowding |
| `archive.mbt`, `epsilon_archive.mbt` | `ParetoArchive`, `EpsilonArchive` | `O(M |A|)` per online insertion (`|A|` bounded by `ε`-boxes in `EpsilonArchive`) |
| `hv_exact.mbt`, `hv_wfg.mbt` | `hypervolume_2d`, `hypervolume_3d`, `hypervolume`, `hypervolume_inclusion_exclusion` | Strict worst-case `O(N log N)` in 2D/3D (AVL active staircase); exact WFG slicing terminating at 3D sweeps for `M >= 4` |
| `hv_contrib.mbt`, `pruning.mbt` | `hypervolume_contributions`, `least_hypervolume_contributor`, `prune_by_hypervolume`, `prune_by_crowding` | `O(N log N)` 2D front contributions; exact WFG `limitSet` for general `M` |
| `indicators.mbt` | `gd`, `gd_plus`, `igd`, `igd_plus`, `epsilon_additive`, `epsilon_multiplicative`, `spacing`, `maximum_spread` | `O(M |A| |R|)` reference indicators; `O(M |A|^2)` `spacing`; `O(M |A|)` `maximum_spread` |
| `weights.mbt`, `r2_eaf.mbt` | `simplex_lattice_weights`, `r2_indicator`, `eaf_2d_evaluate`, `eaf_2d_quantile` | `O(M |A| |W|)` for `R2`; `O(K log K + |Q| K)` for `eaf_2d_evaluate`; `O(K log K + U R log R)` for `eaf_2d_quantile` (`K` total run points across `R` runs, `U <= K` unique front `x`-coordinates) |
| `mcdm.mbt` | `knee_scores`, `knee_point_index`, `topsis_scores`, `topsis_rank`, `utopia_nadir_compromise`, `asf_select` | `O(M^3 + M N)` knee hyperplane normal; `O(M N + N log N)` TOPSIS ranking |
| `benchmarks.mbt` | `zdt1_*`, `zdt2_*`, `zdt3_*`, `dtlz1_*`, `dtlz2_*` | `O(D)` per evaluation |

---

## Reproducible Verification & Engineering Examples

Requires `moon` toolchain (`moonc >= v1.0.0-rc1`). From the repository root:

```bash
# 1. Zero-warning static type-check, build, and execute all 39 unit & property-based stress tests across backends
moon check --deny-warn
moon build
moon test --target wasm
moon test --target wasm-gc
moon test --target js

# 2. Example 1: 3D Porous TPMS Lattice Metamaterial Pareto Pruning & Knee Selection
moon run cmd/tpms_lattice_design

# 3. Example 2: 4D EV Battery Cold-Plate Epsilon Archive & IGD+ / WFG-HV Solver Comparison
moon run cmd/battery_coldplate

# 4. Example 3: Multi-Run Stochastic Portfolio 2D Empirical Attainment Function (EAF)
moon run cmd/portfolio_eaf
```

---

## References

1. Fonseca, C. M., Paquete, L., & López-Ibáñez, M. (2006). *An improved dimension-sweep algorithm for the hypervolume indicator*. IEEE CEC, 1157–1163.
2. While, L., Bradstreet, L., & Barone, L. (2012). *A fast way of calculating exact hypervolumes*. IEEE Transactions on Evolutionary Computation, 16(1), 86–95.
3. Laumanns, M., Thiele, L., Deb, K., & Zitzler, E. (2002). *Combining convergence and diversity in evolutionary multiobjective optimization*. Evolutionary Computation, 10(3), 263–282.
4. Ishibuchi, H., Masuda, H., Tanigaki, Y., & Nojima, Y. (2015). *Modified distance calculation in generational distance and inverted generational distance*. EMO 2015, LNCS 9019, 110–125.
5. Zitzler, E., Thiele, L., Laumanns, M., Fonseca, C. M., & da Fonseca, V. G. (2003). *Performance assessment of multiobjective optimizers: An analysis and review*. IEEE TEVC, 7(2), 117–132.
6. Grunert da Fonseca, V., Fonseca, C. M., & Hall, A. O. (2001). *Inferential performance assessment of stochastic optimisers and the attainment function*. EMO 2001, LNCS 1993, 213–225.

## License

Released under the [MIT License](https://github.com/TVpoet/pareto/blob/main/LICENSE).
