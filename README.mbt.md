# TVpoet/pareto — Runnable Doc-Tests (`README.mbt.md`)

This file contains executable MoonBit documentation tests verified by `moon check --deny-warn` and `moon test --target all` across `wasm`, `wasm-gc`, `js`, and `native` targets.

For the full project overview, API complexity table, live Browser Studio link, and engineering examples, see [README.md](https://github.com/TVpoet/pareto/blob/main/README.md) ([简体中文](https://github.com/TVpoet/pareto/blob/main/README_zh.md)).

## 1. Mixed-Direction 3D `ParetoArchive`, Exact AVL `hypervolume_3d`, and `knee_point_index`

```mbt check
///|
test "doc: 3D ParetoArchive, exact AVL hypervolume_3d, and knee_point_index" {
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
  // Strictly dominated by gyroid_graded -> automatically rejected
  let _ = archive.insert([150.0, 0.55, 165.0], "dominated_trial")

  assert_eq(archive.len(), 4)
  let front = archive.objectives_matrix()
  let hv3 = @pareto.hypervolume_3d(front, [50.0, 1.20, 300.0], directions=dirs)
  assert_true(hv3 > 20000.0)
  assert_eq(@pareto.knee_point_index(front, directions=dirs), 3)
}
```

## 2. `nsga2_optimize` and Pareto-Compliant `igd_plus` on ZDT1

```mbt check
///|
test "doc: nsga2_optimize and igd_plus on ZDT1" {
  let lower = Array::make(6, 0.0)
  let upper = Array::make(6, 1.0)
  let bounds = @pareto.Bounds::new(lower, upper)
  let cfg = @pareto.Nsga2Config::default(
    6,
    population_size=24,
    generations=30,
    seed=42UL,
  )
  let ref_pt = [1.1, 1.1]
  let f = @pareto.zdt1_evaluate
  let result = @pareto.nsga2_optimize(bounds, f, cfg, hv_ref_point=ref_pt)
  let front = result.pareto_solutions.map(fn(s) { s.objectives })
  let ref_front = @pareto.zdt1_front(100)
  let igdp = @pareto.igd_plus(front, ref_front)
  let hv = @pareto.hypervolume_2d(front, ref_pt)
  assert_eq(result.hypervolume_history.length(), 31)
  assert_true(front.length() >= 8)
  assert_true(igdp < 0.15)
  assert_true(hv > 0.60)
}
```

## 3. `moead_optimize` (Decomposition) and `smsemoa_optimize` (Exact Hypervolume)

```mbt check
///|
test "doc: moead_optimize and smsemoa_optimize on ZDT1" {
  let lower = Array::make(6, 0.0)
  let upper = Array::make(6, 1.0)
  let bounds = @pareto.Bounds::new(lower, upper)
  let ref_front = @pareto.zdt1_front(100)

  let moead_cfg = @pareto.MoeadConfig::default(
    6,
    2,
    19,
    generations=30,
    decomposition=@pareto.Tchebycheff,
    seed=7UL,
  )
  let moead_res = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    moead_cfg,
    hv_ref_point=[1.1, 1.1],
  )
  let moead_front = moead_res.pareto_solutions.map(fn(s) { s.objectives })
  assert_true(moead_front.length() >= 5)
  assert_true(@pareto.igd_plus(moead_front, ref_front) < 0.20)

  let sms_cfg = @pareto.SmsEmoaConfig::default(
    6,
    [1.1, 1.1],
    population_size=24,
    generations=30,
    seed=11UL,
  )
  let sms_res = @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, sms_cfg)
  let sms_front = sms_res.pareto_solutions.map(fn(s) { s.objectives })
  let sms_hv = @pareto.hypervolume_2d(sms_front, [1.1, 1.1])
  assert_true(sms_front.length() >= 5)
  assert_true(sms_hv > 0.60)
}
```
