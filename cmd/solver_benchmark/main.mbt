///|
/// Example 4: Equal-Budget Multi-Objective Solver Benchmark (`NSGA-II` vs `MOEA/D` vs `SMS-EMOA`)
/// Benchmarks 4 pure-MoonBit evolutionary algorithms side-by-side on:
///   1. 2D ZDT1 (convex front, D = 10 decision variables)
///   2. 3D DTLZ2 (unit spherical octant, D = 7 decision variables)
fn fmt4(v : Double) -> String {
  if v.is_nan() || v.is_inf() || v.abs() > 1.0e5 {
    return "\{v}"
  }
  let neg = v < 0.0
  let scaled = (v.abs() * 10000.0 + 0.5).floor().to_int()
  let whole = scaled / 10000
  let frac = scaled % 10000
  let frac_str = if frac < 10 {
    "000\{frac}"
  } else if frac < 100 {
    "00\{frac}"
  } else if frac < 1000 {
    "0\{frac}"
  } else {
    "\{frac}"
  }
  if neg {
    "-\{whole}.\{frac_str}"
  } else {
    "\{whole}.\{frac_str}"
  }
}

///|
fn fmt_vec(vec : Array[Double]) -> String {
  let mut out = "["
  for i in 0..<vec.length() {
    if i > 0 {
      out = out + ", "
    }
    out = out + fmt4(vec[i])
  }
  out + "]"
}

///|
fn report_solver(
  label : String,
  res : @pareto.OptimizationResult,
  true_front : Array[Array[Double]],
  ref_point : Array[Double],
  r2_weights : Array[Array[Double]],
  ideal : Array[Double],
) -> Unit raise @pareto.ParetoError {
  let front = res.pareto_solutions.map(fn(s) { s.objectives })
  let hv = @pareto.hypervolume(front, ref_point)
  let igdp = @pareto.igd_plus(front, true_front)
  let gdp = @pareto.gd_plus(front, true_front)
  let r2 = @pareto.r2_indicator(front, r2_weights, ideal)
  let sp = @pareto.spacing(front)
  let knee_idx = @pareto.knee_point_index(front)
  let knee_obj = front[knee_idx]
  let hist_len = res.hypervolume_history.length()
  let hv_trace = if hist_len >= 2 {
    "HV(gen0->end)=\{fmt4(res.hypervolume_history[0])}->\{fmt4(res.hypervolume_history[hist_len - 1])}"
  } else {
    "HV=\{fmt4(hv)}"
  }
  println(
    "  \{label} | evals=\{res.evaluations} | |F0|=\{front.length()} | HV=\{fmt4(hv)} | IGD+=\{fmt4(igdp)} | GD+=\{fmt4(gdp)} | R2=\{fmt4(r2)} | SP=\{fmt4(sp)}",
  )
  println("    Knee=\{fmt_vec(knee_obj)} | \{hv_trace}")
}

///|
fn run_zdt1_suite() -> Unit raise @pareto.ParetoError {
  let n_vars = 10
  let bounds = @pareto.Bounds::new(
    Array::make(n_vars, 0.0),
    Array::make(n_vars, 1.0),
  )
  let ref_pt = [1.1, 1.1]
  let true_front = @pareto.zdt1_front(250)
  let r2_weights = @pareto.simplex_lattice_weights(2, 29)
  let ideal = [0.0, 0.0]
  let exact_hv = @pareto.hypervolume_2d(true_front, ref_pt)
  let seed = 0x20261230UL

  println(
    "=== Benchmark 1: 2D ZDT1 (D=10, pop=30, gens=50, 1530 evals, ref=[1.1, 1.1]) ===",
  )
  println("  Reference Front (250 pts) Exact 2D HV = \{fmt4(exact_hv)}")

  let nsga_cfg = @pareto.Nsga2Config::default(
    n_vars,
    population_size=30,
    generations=50,
    seed~,
  )
  let nsga_res = @pareto.nsga2_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    nsga_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "NSGA-II              ", nsga_res, true_front, ref_pt, r2_weights, ideal,
  )

  let moead_te_cfg = @pareto.MoeadConfig::default(
    n_vars,
    2,
    29,
    generations=50,
    decomposition=@pareto.Tchebycheff,
    seed~,
  )
  let moead_te_res = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    moead_te_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "MOEA/D (Tchebycheff) ", moead_te_res, true_front, ref_pt, r2_weights, ideal,
  )

  let moead_pbi_cfg = @pareto.MoeadConfig::default(
    n_vars,
    2,
    29,
    generations=50,
    decomposition=@pareto.Pbi(theta=5.0),
    seed~,
  )
  let moead_pbi_res = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    moead_pbi_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "MOEA/D (PBI th=5.0)  ", moead_pbi_res, true_front, ref_pt, r2_weights, ideal,
  )

  let sms_cfg = @pareto.SmsEmoaConfig::default(
    n_vars,
    ref_pt,
    population_size=30,
    generations=50,
    seed~,
  )
  let sms_res = @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, sms_cfg)
  report_solver(
    "SMS-EMOA (Exact HV)  ", sms_res, true_front, ref_pt, r2_weights, ideal,
  )
}

///|
fn run_dtlz2_suite() -> Unit raise @pareto.ParetoError {
  let n_vars = 7
  let bounds = @pareto.Bounds::new(
    Array::make(n_vars, 0.0),
    Array::make(n_vars, 1.0),
  )
  let ref_pt = [1.2, 1.2, 1.2]
  let true_front = @pareto.dtlz2_front(3, 12)
  let r2_weights = @pareto.simplex_lattice_weights(3, 8)
  let ideal = [0.0, 0.0, 0.0]
  let exact_hv = @pareto.hypervolume_3d(true_front, ref_pt)
  let seed = 0x20261230UL
  let eval_dtlz2 = fn(
    x : Array[Double],
  ) -> Array[Double] raise @pareto.ParetoError {
    @pareto.dtlz2_evaluate(x, 3)
  }

  println("")
  println(
    "=== Benchmark 2: 3D DTLZ2 (D=7, pop=28, gens=35, 1008 evals, ref=[1.2, 1.2, 1.2]) ===",
  )
  println(
    "  Reference Front (\{true_front.length()} pts) Exact 3D AVL HV = \{fmt4(exact_hv)}",
  )

  let nsga_cfg = @pareto.Nsga2Config::default(
    n_vars,
    population_size=28,
    generations=35,
    seed~,
  )
  let nsga_res = @pareto.nsga2_optimize(
    bounds,
    eval_dtlz2,
    nsga_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "NSGA-II              ", nsga_res, true_front, ref_pt, r2_weights, ideal,
  )

  let moead_te_cfg = @pareto.MoeadConfig::default(
    n_vars,
    3,
    6,
    generations=35,
    decomposition=@pareto.Tchebycheff,
    seed~,
  )
  let moead_te_res = @pareto.moead_optimize(
    bounds,
    eval_dtlz2,
    moead_te_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "MOEA/D (Tchebycheff) ", moead_te_res, true_front, ref_pt, r2_weights, ideal,
  )

  let moead_pbi_cfg = @pareto.MoeadConfig::default(
    n_vars,
    3,
    6,
    generations=35,
    decomposition=@pareto.Pbi(theta=5.0),
    seed~,
  )
  let moead_pbi_res = @pareto.moead_optimize(
    bounds,
    eval_dtlz2,
    moead_pbi_cfg,
    hv_ref_point=ref_pt,
  )
  report_solver(
    "MOEA/D (PBI th=5.0)  ", moead_pbi_res, true_front, ref_pt, r2_weights, ideal,
  )

  let sms_cfg = @pareto.SmsEmoaConfig::default(
    n_vars,
    ref_pt,
    population_size=28,
    generations=35,
    seed~,
  )
  let sms_res = @pareto.smsemoa_optimize(bounds, eval_dtlz2, sms_cfg)
  report_solver(
    "SMS-EMOA (Exact HV)  ", sms_res, true_front, ref_pt, r2_weights, ideal,
  )
}

///|
fn main {
  try {
    println(
      "=== Example 4: Pure MoonBit MOEA Solver Benchmark (NSGA-II vs MOEA/D vs SMS-EMOA) ===",
    )
    run_zdt1_suite()
    run_dtlz2_suite()
  } catch {
    err => println("Unexpected error: \{err}")
  }
}
