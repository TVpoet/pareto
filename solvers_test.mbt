///|
fn unit_bounds(dim : Int32) -> @pareto.Bounds raise @pareto.ParetoError {
  @pareto.Bounds::new(Array::make(dim, 0.0), Array::make(dim, 1.0))
}

///|
fn mixed_max_min_eval(
  x : Array[Double],
) -> Array[Double] raise @pareto.ParetoError {
  @pareto.validate_point(x)
  let mut tail = 0.0
  for i in 1..<x.length() {
    tail = tail + x[i]
  }
  let g = 1.0 + 4.0 * tail / (x.length() - 1).to_double()
  // Objective 0 (Maximize): optimal range [1.0, 2.0] at g = 1
  let f0 = (1.0 + x[0].sqrt()) / g
  // Objective 1 (Minimize): optimal range [1.0, 2.0] at g = 1
  let f1 = g * (1.0 + x[0] * x[0])
  [f0, f1]
}

///|
fn mixed_max_min_front(n_points : Int32) -> Array[Array[Double]] {
  let denom = (n_points - 1).to_double()
  Array::makei(n_points, fn(i) {
    let t = i.to_double() / denom
    [1.0 + t.sqrt(), 1.0 + t * t]
  })
}

///|
test "moead_optimize converges on 2D ZDT1 with Tchebycheff, PBI and WeightedSum" {
  let bounds = unit_bounds(8)
  let ref_pt = [1.1, 1.1]
  let true_front = @pareto.zdt1_front(200)

  let cfg_te = @pareto.MoeadConfig::default(
    8,
    2,
    29,
    generations=60,
    decomposition=@pareto.Tchebycheff,
    seed=0x20261230UL,
  )
  let res_te = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    cfg_te,
    hv_ref_point=ref_pt,
  )
  assert_eq(res_te.generations, 60)
  assert_eq(res_te.population.length(), 30)
  assert_eq(res_te.evaluations, 30 + 30 * 60)
  assert_eq(res_te.hypervolume_history.length(), 61)
  assert_true(res_te.pareto_solutions.length() >= 10)
  let front_te = res_te.pareto_solutions.map(fn(s) { s.objectives })
  let hv_te = @pareto.hypervolume_2d(front_te, ref_pt)
  let igdp_te = @pareto.igd_plus(front_te, true_front)
  assert_true(hv_te > 0.75)
  assert_true(igdp_te < 0.08)
  assert_true((hv_te - res_te.hypervolume_history[60]).abs() < 1.0e-11)

  // Determinism check with identical seed
  let res_te_dup = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    cfg_te,
    hv_ref_point=ref_pt,
  )
  assert_eq(res_te_dup, res_te)

  let cfg_pbi = @pareto.MoeadConfig::default(
    8,
    2,
    29,
    generations=60,
    decomposition=@pareto.Pbi(theta=5.0),
    seed=0x20261231UL,
  )
  let res_pbi = @pareto.moead_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    cfg_pbi,
    hv_ref_point=ref_pt,
  )
  assert_true(res_pbi.pareto_solutions.length() >= 10)
  let front_pbi = res_pbi.pareto_solutions.map(fn(s) { s.objectives })
  let hv_pbi = @pareto.hypervolume_2d(front_pbi, ref_pt)
  let igdp_pbi = @pareto.igd_plus(front_pbi, true_front)
  assert_true(hv_pbi > 0.75)
  assert_true(igdp_pbi < 0.08)

  let cfg_ws = @pareto.MoeadConfig::default(
    8,
    2,
    29,
    generations=60,
    decomposition=@pareto.WeightedSum,
    seed=0x20261232UL,
  )
  let res_ws = @pareto.moead_optimize(bounds, @pareto.zdt1_evaluate, cfg_ws)
  assert_eq(res_ws.hypervolume_history.length(), 0)
  let front_ws = res_ws.pareto_solutions.map(fn(s) { s.objectives })
  assert_true(@pareto.hypervolume_2d(front_ws, ref_pt) > 0.65)
  assert_true(@pareto.gd_plus(front_ws, true_front) < 0.05)
}

///|
test "moead_optimize converges on 3D DTLZ2 sphere with IGD+ and AVL 3D HV" {
  let bounds = unit_bounds(7)
  let eval_dtlz2 = fn(
    x : Array[Double],
  ) -> Array[Double] raise @pareto.ParetoError {
    @pareto.dtlz2_evaluate(x, 3)
  }
  let true_front = @pareto.dtlz2_front(3, 12)
  let ref_pt = [1.2, 1.2, 1.2]

  let cfg = @pareto.MoeadConfig::default(
    7,
    3,
    6,
    generations=60,
    decomposition=@pareto.Pbi(theta=5.0),
    seed=0x20260303UL,
  )
  let res = @pareto.moead_optimize(bounds, eval_dtlz2, cfg, hv_ref_point=ref_pt)
  // C(6 + 3 - 1, 2) = C(8, 2) = 28 simplex weight vectors
  assert_eq(res.population.length(), 28)
  assert_eq(res.evaluations, 28 + 28 * 60)
  assert_true(res.pareto_solutions.length() >= 15)
  let front = res.pareto_solutions.map(fn(s) { s.objectives })
  let igdp = @pareto.igd_plus(front, true_front)
  let hv3 = @pareto.hypervolume_3d(front, ref_pt)
  assert_true(igdp < 0.08)
  assert_true(hv3 > 0.80)
  assert_true(res.hypervolume_history[60] > res.hypervolume_history[0])
}

///|
test "moead_optimize and smsemoa_optimize handle mixed Maximize/Minimize directions" {
  let bounds = unit_bounds(5)
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let ref_pt = [0.5, 2.5]
  let true_front = mixed_max_min_front(150)

  let moead_cfg = @pareto.MoeadConfig::default(
    5,
    2,
    24,
    generations=50,
    decomposition=@pareto.Tchebycheff,
    seed=0x20260501UL,
    directions=dirs,
  )
  let moead_res = @pareto.moead_optimize(
    bounds,
    mixed_max_min_eval,
    moead_cfg,
    hv_ref_point=ref_pt,
  )
  let moead_front = moead_res.pareto_solutions.map(fn(s) { s.objectives })
  assert_true(moead_front.length() >= 8)
  let mut max_f0 = -1.0 / 0.0
  let mut min_f1 = 1.0 / 0.0
  for i in 0..<moead_front.length() {
    if moead_front[i][0] > max_f0 {
      max_f0 = moead_front[i][0]
    }
    if moead_front[i][1] < min_f1 {
      min_f1 = moead_front[i][1]
    }
  }
  assert_true(max_f0 > 1.85)
  assert_true(min_f1 < 1.15)
  assert_true(@pareto.igd_plus(moead_front, true_front, directions=dirs) < 0.08)

  let sms_cfg = @pareto.SmsEmoaConfig::default(
    5,
    ref_pt,
    population_size=24,
    generations=35,
    seed=0x20260502UL,
    directions=dirs,
  )
  let sms_res = @pareto.smsemoa_optimize(bounds, mixed_max_min_eval, sms_cfg)
  for g in 1..<sms_res.hypervolume_history.length() {
    assert_true(
      sms_res.hypervolume_history[g] + 1.0e-12 >=
      sms_res.hypervolume_history[g - 1],
    )
  }
  let sms_front = sms_res.pareto_solutions.map(fn(s) { s.objectives })
  assert_true(@pareto.igd_plus(sms_front, true_front, directions=dirs) < 0.08)
}

///|
test "smsemoa_optimize on 2D ZDT1 maintains monotonic HV and converges above 0.70" {
  let bounds = unit_bounds(8)
  let ref_pt = [1.1, 1.1]
  let true_front = @pareto.zdt1_front(200)
  let cfg = @pareto.SmsEmoaConfig::default(
    8,
    ref_pt,
    population_size=30,
    generations=40,
    seed=0x20261230UL,
  )
  let res = @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, cfg)
  assert_eq(res.generations, 40)
  assert_eq(res.population.length(), 30)
  assert_eq(res.evaluations, 30 + 30 * 40)
  assert_eq(res.hypervolume_history.length(), 41)
  for g in 1..<res.hypervolume_history.length() {
    assert_true(
      res.hypervolume_history[g] + 1.0e-12 >= res.hypervolume_history[g - 1],
    )
  }
  let front = res.pareto_solutions.map(fn(s) { s.objectives })
  let final_hv = @pareto.hypervolume_2d(front, ref_pt)
  assert_true((final_hv - res.hypervolume_history[40]).abs() < 1.0e-11)
  assert_true(final_hv > 0.75)
  assert_true(@pareto.igd_plus(front, true_front) < 0.08)

  // Exact reproducibility check
  let res_dup = @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, cfg)
  assert_eq(res_dup, res)
}

///|
test "smsemoa_optimize on 3D DTLZ2 steadily grows exact 3D AVL hypervolume" {
  let bounds = unit_bounds(7)
  let ref_pt = [1.2, 1.2, 1.2]
  let eval_dtlz2 = fn(
    x : Array[Double],
  ) -> Array[Double] raise @pareto.ParetoError {
    @pareto.dtlz2_evaluate(x, 3)
  }
  let true_front = @pareto.dtlz2_front(3, 10)
  let cfg = @pareto.SmsEmoaConfig::default(
    7,
    ref_pt,
    population_size=24,
    generations=30,
    seed=0x20260707UL,
  )
  let res = @pareto.smsemoa_optimize(bounds, eval_dtlz2, cfg)
  assert_eq(res.hypervolume_history.length(), 31)
  for g in 1..<res.hypervolume_history.length() {
    assert_true(
      res.hypervolume_history[g] + 1.0e-12 >= res.hypervolume_history[g - 1],
    )
  }
  let hv_first = res.hypervolume_history[0]
  let hv_last = res.hypervolume_history[30]
  assert_true(hv_last > hv_first)
  assert_true(hv_last > 0.75)
  let front = res.pareto_solutions.map(fn(s) { s.objectives })
  assert_true(@pareto.igd_plus(front, true_front) < 0.12)
}

///|
test "moead and smsemoa reject invalid configuration parameters and dimension mismatches" {
  let bounds = unit_bounds(4)

  // divisions < 1
  let bad_div_default : Result[@pareto.MoeadConfig, @pareto.ParetoError] = Ok(
    @pareto.MoeadConfig::default(4, 2, 0),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_div_default is Err(@pareto.InvalidParameter(_)))

  // neighbor_size <= 0
  let base_moead = @pareto.MoeadConfig::default(4, 2, 10)
  let bad_neighbor_cfg : @pareto.MoeadConfig = {
    ..base_moead,
    neighbor_size: 0,
  }
  let bad_neighbor : Result[@pareto.OptimizationResult, @pareto.ParetoError] = Ok(
    @pareto.moead_optimize(bounds, @pareto.zdt1_evaluate, bad_neighbor_cfg),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_neighbor is Err(@pareto.InvalidParameter(_)))

  // negative PBI theta
  let bad_pbi : Result[@pareto.MoeadConfig, @pareto.ParetoError] = Ok(
    @pareto.MoeadConfig::default(
      4,
      2,
      10,
      decomposition=@pareto.Pbi(theta=-1.0),
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_pbi is Err(@pareto.InvalidParameter(_)))

  // population_size < 4
  let bad_pop_default : Result[@pareto.SmsEmoaConfig, @pareto.ParetoError] = Ok(
    @pareto.SmsEmoaConfig::default(4, [1.1, 1.1], population_size=3),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_pop_default is Err(@pareto.InvalidParameter(_)))

  let base_sms = @pareto.SmsEmoaConfig::default(4, [1.1, 1.1])
  let bad_pop_cfg : @pareto.SmsEmoaConfig = { ..base_sms, population_size: 2, }
  let bad_pop_run : Result[@pareto.OptimizationResult, @pareto.ParetoError] = Ok(
    @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, bad_pop_cfg),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_pop_run is Err(@pareto.InvalidParameter(_)))

  // mismatched ref_point dimension vs directions and vs objective vector
  let bad_ref_dirs : Result[@pareto.SmsEmoaConfig, @pareto.ParetoError] = Ok(
    @pareto.SmsEmoaConfig::default(4, [1.1, 1.1, 1.1], directions=[
      @pareto.Minimize,
      @pareto.Minimize,
    ]),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_ref_dirs, Err(@pareto.DimensionMismatch(expected=3, actual=2)))

  let bad_ref_eval_cfg = @pareto.SmsEmoaConfig::default(
    4,
    [1.1, 1.1, 1.1],
    population_size=6,
    generations=2,
  )
  let bad_ref_eval : Result[@pareto.OptimizationResult, @pareto.ParetoError] = Ok(
    @pareto.smsemoa_optimize(bounds, @pareto.zdt1_evaluate, bad_ref_eval_cfg),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_ref_eval, Err(@pareto.DimensionMismatch(expected=3, actual=2)))

  let ref3 = [1.1, 1.1, 1.1]
  let bad_moead_hv : Result[@pareto.OptimizationResult, @pareto.ParetoError] = Ok(
    @pareto.moead_optimize(
      bounds,
      @pareto.zdt1_evaluate,
      base_moead,
      hv_ref_point=ref3,
    ),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_moead_hv, Err(@pareto.DimensionMismatch(expected=2, actual=3)))
}
