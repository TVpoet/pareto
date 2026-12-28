# Example 3: Stochastic Portfolio 2D Empirical Attainment Analysis (`cmd/portfolio_eaf`)

Runnable engineering example demonstrating multi-run stochastic frontier aggregation via the exact 2D Empirical Attainment Function (EAF) and compromise portfolio selection using [`TVpoet/pareto`](https://github.com/TVpoet/pareto).

## Problem Formulation

Aggregates 7 independent stochastic evolutionary runs of an equity-allocation frontier under two conflicting risk–return objectives:

| Index | Objective | Direction | Meaning |
|---:|---|---|---|
| `0` | `Expected Return` | `Maximize` | Expected annualized portfolio return `[%]` |
| `1` | `Tail CVaR` | `Minimize` | 95% Conditional Value-at-Risk tail loss `[%]` |

## Core `TVpoet/pareto` APIs Demonstrated

- `eaf_2d_quantile` (`O(K log K + U R log R)` exact extraction of best `15%`, median `50%`, and worst-case guaranteed `100%` empirical attainment surfaces in original `[Maximize, Minimize]` coordinates);
- `eaf_2d_evaluate` (pointwise attainment probability verification across runs);
- `spacing` (Schott L1 nearest-neighbor uniformity indicator on the median attainment front);
- `utopia_nadir_compromise` (weighted min–max normalized Utopia distance selection).

## Run from Repository Root

```bash
moon run cmd/portfolio_eaf
```

Source: [`cmd/portfolio_eaf/main.mbt`](https://github.com/TVpoet/pareto/blob/main/cmd/portfolio_eaf/main.mbt)
