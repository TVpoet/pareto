# Example 2: 4D EV Battery Cold-Plate Microchannel Benchmarking (`cmd/battery_coldplate`)

Runnable engineering example demonstrating bounded-cardinality Laumanns `ε`-box archiving and Pareto-compliant 4-objective optimizer benchmarking using [`TVpoet/pareto`](https://github.com/TVpoet/pareto).

## Problem Formulation

Compares two design-space exploration strategies (`Solver A`: balanced microchannel grid vs. `Solver B`: coarse high-velocity biased search) across four conflicting thermal-hydraulic and structural minimization objectives:

| Index | Objective | Direction | Unit & Meaning |
|---:|---|---|---|
| `0` | `dT_max` | `Minimize` | Peak cell temperature rise `[K]` |
| `1` | `sigma_T` | `Minimize` | Pack temperature non-uniformity spread `[K]` |
| `2` | `P_pump` | `Minimize` | Coolant hydraulic pumping power `[W]` |
| `3` | `m_plate` | `Minimize` | Cold-plate structural mass `[kg]` |

## Core `TVpoet/pareto` APIs Demonstrated

- `EpsilonArchive::new` and `EpsilonArchive::insert` (`ε = [0.4, 0.15, 1.5, 0.08]` bounded `ε`-box dominance grid with intra-box ideal-corner refinement);
- `pareto_front` (pooled 4D reference Pareto front extraction);
- `hypervolume` (exact 4D WFG dimension-slicing recursion terminating at `O(N log N)` 3D AVL plane sweeps);
- `igd_plus` (Ishibuchi weakly Pareto-compliant modified IGD), `epsilon_additive`, `simplex_lattice_weights`, and `r2_indicator`.

## Run from Repository Root

```bash
moon run cmd/battery_coldplate
```

Source: [`cmd/battery_coldplate/main.mbt`](https://github.com/TVpoet/pareto/blob/main/cmd/battery_coldplate/main.mbt)
