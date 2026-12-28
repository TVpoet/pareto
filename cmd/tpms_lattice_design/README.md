# Example 1: 3D Porous TPMS Lattice Metamaterial Selection (`cmd/tpms_lattice_design`)

Runnable engineering example demonstrating mixed-direction 3D Pareto archiving, exact worst-case `O(N log N)` 3D Fonseca–Paquete–López hypervolume evaluation, SMS-EMOA hypervolume-contribution archive pruning, and multi-criteria compromise decision making (MCDM) using [`TVpoet/pareto`](https://github.com/TVpoet/pareto).

## Problem Formulation

Evaluates 120 functionally graded porous Triply Periodic Minimal Surface (TPMS) lattice candidates across four topologies (`Gyroid`, `Diamond`, `Primitive`, `I-WP`), 10 relative density steps, and 3 functional grading levels under three conflicting structural objectives:

| Index | Objective | Direction | Physical Meaning |
|---:|---|---|---|
| `0` | `E*/Es` | `Maximize` | Effective elastic modulus ratio (Gibson–Ashby scaling) |
| `1` | `rho` | `Minimize` | Relative density / structural mass fraction |
| `2` | `Kt` | `Minimize` | Peak von Mises stress concentration factor |

## Core `TVpoet/pareto` APIs Demonstrated

- `ParetoArchive::new` and `ParetoArchive::insert` with `duplicate_tol` Chebyshev jitter suppression;
- `ParetoArchive::ideal_point` and exact `hypervolume_3d` (AVL-maintained 2D active staircase);
- `ParetoArchive::prune_to_hypervolume` (greedy minimum exclusive-hypervolume eviction down to 6 manufacturable candidates);
- `knee_point_index` (maximum convex-bulge knee detection), `topsis_best`, and `asf_select` (Wierzbicki's Achievement Scalarizing Function).

## Run from Repository Root

```bash
moon run cmd/tpms_lattice_design
```

Source: [`cmd/tpms_lattice_design/main.mbt`](https://github.com/TVpoet/pareto/blob/main/cmd/tpms_lattice_design/main.mbt)
