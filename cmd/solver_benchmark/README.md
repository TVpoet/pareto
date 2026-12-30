# Example 4: Equal-Budget Multi-Objective Solver Benchmark (`cmd/solver_benchmark`)

Runnable benchmark CLI comparing all three pure-MoonBit multi-objective evolutionary optimizers included in [`TVpoet/pareto`](https://github.com/TVpoet/pareto) (`NSGA-II`, `MOEA/D` under both Tchebycheff and PBI scalarization, and exact-hypervolume steady-state `SMS-EMOA`) under matched function-evaluation budgets.

## Benchmark Suite

| Suite | Objectives (`M`) | Variables (`D`) | Population / Weights | Generations | Budget | Reference Point |
|---|---:|---:|---:|---:|---:|---|
| `ZDT1` | `2` (convex) | `10` | `30` (`divisions = 29`) | `50` | `1,530` | `[1.1, 1.1]` |
| `DTLZ2` | `3` (unit sphere) | `7` | `28` (`divisions = 6`) | `35` | `1,008` | `[1.2, 1.2, 1.2]` |

## Quality Metrics Reported per Solver

- **Exact `HV`**: 2D `O(N log N)` staircase sweep (`ZDT1`) and 3D AVL Fonseca–Paquete–López plane sweep (`DTLZ2`), alongside generation-1 to final-generation HV progression;
- **`IGD+` & `GD+`**: Ishibuchi weakly Pareto-compliant convergence and coverage distances against analytical reference fronts (`zdt1_front`, `dtlz2_front`);
- **`R2`**: Brockhoff–Wagner–Trautmann utility indicator over Das–Dennis simplex weights;
- **`Spacing`**: Schott L1 nearest-neighbor uniformity indicator;
- **Front Size `|F0|`** and **Maximum-Bulge Knee Solution** (`knee_point_index`).

## Run from Repository Root

```bash
moon run cmd/solver_benchmark
```

Source: [`cmd/solver_benchmark/main.mbt`](https://github.com/TVpoet/pareto/blob/main/cmd/solver_benchmark/main.mbt)
