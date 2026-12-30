# `cmd/studio_wasm` — Pure MoonBit Browser Studio Engine Bridge

This package compiles the `TVpoet/pareto` v0.2.0 multi-objective optimization & exact hypervolume engine directly to a zero-dependency ES module (`web/pareto_engine.js`) via MoonBit's JS target while remaining 100% pure target-agnostic MoonBit (passes `moon test --target all` on `wasm`, `wasm-gc`, `js`, and `native`).

## Exported Functions

- `run_benchmark(problem : String, solver : String, pop_size : Int, generations : Int, seed : Int) -> String`
  - Supported `problem`: `"tpms_3d"`, `"zdt1"`, `"zdt2"`, `"zdt3"`, `"dtlz2_3d"`
  - Supported `solver`: `"nsga2"`, `"moead_tch"`, `"moead_pbi"`, `"smsemoa"`
  - Returns a JSON string containing `front`, `reference_front`, `hv`, `hv_history`, `hv_contributions`, `igd_plus`, `gd_plus`, `r2`, `spacing`, `knee_index`, `topsis_index`, `topsis_scores`, and `evaluations`.
- `evaluate_custom_front(csv_text : String, directions_csv : String, ref_csv : String) -> String`
  - Parses 2D–6D CSV or whitespace-delimited objective rows (with optional header/comments), extracts the exact Pareto front, and returns exact 2D sweep / 3D AVL / ND WFG hypervolume, exclusive HV contributions, Schott spacing, maximum spread, knee-point index, and TOPSIS ranking as JSON.

## Building the Browser Bundle

```bash
# POSIX / macOS / Linux / CI
bash scripts/build-web.sh

# Windows PowerShell
powershell -ExecutionPolicy Bypass -File scripts/build-web.ps1
```
