///|
test "Bounds validation, defensive copying and dimension queries" {
  let lo = [0.0, -5.0, 2.0]
  let hi = [1.0, 5.0, 2.0]
  let b = @pareto.Bounds::new(lo, hi)
  assert_eq(b.dim(), 3)
  assert_eq(b.lower, [0.0, -5.0, 2.0])
  assert_eq(b.upper, [1.0, 5.0, 2.0])
  // Mutating caller arrays must not affect constructed Bounds
  lo[0] = -99.0
  hi[1] = 99.0
  assert_eq(b.lower[0], 0.0)
  assert_eq(b.upper[1], 5.0)

  let err_empty : Result[@pareto.Bounds, @pareto.ParetoError] = Ok(
    @pareto.Bounds::new([], []),
  ) catch {
    e => Err(e)
  }
  assert_true(err_empty is Err(@pareto.InvalidParameter(_)))

  let err_dim : Result[@pareto.Bounds, @pareto.ParetoError] = Ok(
    @pareto.Bounds::new([0.0, 0.0], [1.0]),
  ) catch {
    e => Err(e)
  }
  assert_eq(err_dim, Err(@pareto.DimensionMismatch(expected=2, actual=1)))

  let err_order : Result[@pareto.Bounds, @pareto.ParetoError] = Ok(
    @pareto.Bounds::new([2.0, 0.0], [1.0, 5.0]),
  ) catch {
    e => Err(e)
  }
  assert_true(err_order is Err(@pareto.InvalidParameter(_)))

  let nan = 0.0 / 0.0
  let err_nan : Result[@pareto.Bounds, @pareto.ParetoError] = Ok(
    @pareto.Bounds::new([nan], [1.0]),
  ) catch {
    e => Err(e)
  }
  assert_true(err_nan is Err(@pareto.InvalidParameter(_)))

  let inf = 1.0 / 0.0
  let err_inf : Result[@pareto.Bounds, @pareto.ParetoError] = Ok(
    @pareto.Bounds::new([0.0], [inf]),
  ) catch {
    e => Err(e)
  }
  assert_true(err_inf is Err(@pareto.InvalidParameter(_)))
}

///|
test "DeterministicRng reproducibility, zero-seed safety and range invariants" {
  let rng_a = @pareto.DeterministicRng::new(0x123456789ABCDEF0UL)
  let rng_b = @pareto.DeterministicRng::new(0x123456789ABCDEF0UL)
  let rng_c = @pareto.DeterministicRng::new(0x123456789ABCDEF1UL)
  let mut diff_count = 0
  for _i in 0..<200 {
    let ua = rng_a.next_unit()
    let ub = rng_b.next_unit()
    let uc = rng_c.next_unit()
    assert_eq(ua, ub)
    assert_true(ua >= 0.0 && ua < 1.0)
    assert_true(uc >= 0.0 && uc < 1.0)
    if ua != uc {
      diff_count = diff_count + 1
    }
  }
  assert_true(diff_count > 190)

  // Zero seed must map to a valid non-zero state and generate varying samples
  let rng_zero = @pareto.DeterministicRng::new(0UL)
  let first = rng_zero.next_unit()
  let mut varied = false
  for _i in 0..<20 {
    let u = rng_zero.next_unit()
    assert_true(u >= 0.0 && u < 1.0)
    if u != first {
      varied = true
    }
  }
  assert_true(varied)

  // next_int bounds and uniform coverage across 7 buckets
  let buckets = Array::make(7, 0)
  for _i in 0..<700 {
    let v = rng_a.next_int(7)
    assert_true(v >= 0 && v < 7)
    buckets[v] = buckets[v] + 1
  }
  for k in 0..<7 {
    assert_true(buckets[k] > 50)
  }
  assert_eq(rng_a.next_int(0), 0)
  assert_eq(rng_a.next_int(1), 0)
  assert_eq(rng_a.next_int(-4), 0)
}

///|
test "Latin Hypercube Sampling stratification, bounds clamping and determinism" {
  let bounds = @pareto.Bounds::new([-10.0, 0.0, 5.0], [10.0, 1.0, 5.0])
  let n = 25
  let s1 = @pareto.latin_hypercube_sample(bounds, n, seed=2026UL)
  let s2 = @pareto.latin_hypercube_sample(bounds, n, seed=2026UL)
  assert_eq(s1, s2)
  assert_eq(s1.length(), n)

  // Verify exact one-sample-per-stratum property on each non-degenerate dimension
  let strata0 = Array::make(n, 0)
  let strata1 = Array::make(n, 0)
  for i in 0..<n {
    let x = s1[i]
    assert_eq(x.length(), 3)
    assert_true(x[0] >= -10.0 && x[0] <= 10.0)
    assert_true(x[1] >= 0.0 && x[1] <= 1.0)
    assert_eq(x[2], 5.0)
    let b0 = ((x[0] + 10.0) / 20.0 * n.to_double()).floor().to_int()
    let b1 = (x[1] * n.to_double()).floor().to_int()
    let idx0 = if b0 >= n { n - 1 } else { b0 }
    let idx1 = if b1 >= n { n - 1 } else { b1 }
    strata0[idx0] = strata0[idx0] + 1
    strata1[idx1] = strata1[idx1] + 1
  }
  for k in 0..<n {
    assert_eq(strata0[k], 1)
    assert_eq(strata1[k], 1)
  }

  let bad_n : Result[Array[Array[Double]], @pareto.ParetoError] = Ok(
    @pareto.latin_hypercube_sample(bounds, 0),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_n is Err(@pareto.InvalidParameter(_)))
}

///|
test "SBX crossover and polynomial mutation enforce strict bounds and edge semantics" {
  let bounds = @pareto.Bounds::new([-2.0, 0.0, 3.5], [4.0, 1.0, 3.5])
  let p1 = [-1.9, 0.05, 3.5]
  let p2 = [3.9, 0.95, 3.5]
  let rng = @pareto.DeterministicRng::new(777UL)

  // crossover_prob = 0.0 preserves parents exactly
  let (no_c1, no_c2) = @pareto.sbx_crossover(p1, p2, bounds, 0.0, 15.0, rng)
  assert_eq(no_c1, p1)
  assert_eq(no_c2, p2)

  // crossover_prob = 1.0 generates varied offspring strictly inside bounds
  let mut changed_sbx = false
  for _trial in 0..<100 {
    let (c1, c2) = @pareto.sbx_crossover(p1, p2, bounds, 1.0, 15.0, rng)
    for d in 0..<bounds.dim() {
      assert_false(c1[d].is_nan() || c1[d].is_inf())
      assert_false(c2[d].is_nan() || c2[d].is_inf())
      assert_true(c1[d] >= bounds.lower[d] && c1[d] <= bounds.upper[d])
      assert_true(c2[d] >= bounds.lower[d] && c2[d] <= bounds.upper[d])
    }
    assert_eq(c1[2], 3.5)
    assert_eq(c2[2], 3.5)
    if c1 != p1 && c1 != p2 {
      changed_sbx = true
    }
  }
  assert_true(changed_sbx)

  // mutation_prob = 0.0 preserves vector exactly
  let no_m = @pareto.polynomial_mutation(p1, bounds, 0.0, 20.0, rng)
  assert_eq(no_m, p1)

  // mutation_prob = 1.0 perturbs boundary and interior vectors while strictly respecting bounds
  let at_lower = [-2.0, 0.0, 3.5]
  let at_upper = [4.0, 1.0, 3.5]
  let mut changed_pm = false
  for _trial in 0..<100 {
    let m_lo = @pareto.polynomial_mutation(at_lower, bounds, 1.0, 20.0, rng)
    let m_hi = @pareto.polynomial_mutation(at_upper, bounds, 1.0, 20.0, rng)
    for d in 0..<bounds.dim() {
      assert_false(m_lo[d].is_nan() || m_lo[d].is_inf())
      assert_false(m_hi[d].is_nan() || m_hi[d].is_inf())
      assert_true(m_lo[d] >= bounds.lower[d] && m_lo[d] <= bounds.upper[d])
      assert_true(m_hi[d] >= bounds.lower[d] && m_hi[d] <= bounds.upper[d])
    }
    assert_eq(m_lo[2], 3.5)
    assert_eq(m_hi[2], 3.5)
    if m_lo[0] > -2.0 || m_hi[1] < 1.0 {
      changed_pm = true
    }
  }
  assert_true(changed_pm)

  // Dimension mismatch and invalid parameter validation
  let bad_sbx_dim : Result[(Array[Double], Array[Double]), @pareto.ParetoError] = Ok(
    @pareto.sbx_crossover([0.0, 0.5], p2, bounds, 0.9, 15.0, rng),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_sbx_dim, Err(@pareto.DimensionMismatch(expected=3, actual=2)))

  let bad_pm_prob : Result[Array[Double], @pareto.ParetoError] = Ok(
    @pareto.polynomial_mutation(p1, bounds, 1.5, 20.0, rng),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_pm_prob is Err(@pareto.InvalidParameter(_)))
}

///|
test "NSGA-II converges on ZDT1 with low IGD+, high HV and rising HV history" {
  let dim = 10
  let bounds = @pareto.Bounds::new(Array::make(dim, 0.0), Array::make(dim, 1.0))
  let cfg = @pareto.Nsga2Config::default(
    dim,
    population_size=50,
    generations=80,
    seed=0x20261230UL,
  )
  let ref_pt = [1.1, 1.1]
  let res = @pareto.nsga2_optimize(
    bounds,
    @pareto.zdt1_evaluate,
    cfg,
    hv_ref_point=ref_pt,
  )
  assert_eq(res.generations, 80)
  assert_eq(res.evaluations, 81 * 50)
  assert_eq(res.population.length(), 50)
  assert_eq(res.hypervolume_history.length(), 81)
  assert_true(res.pareto_solutions.length() >= 25)

  let front_objs : Array[Array[Double]] = []
  for i in 0..<res.pareto_solutions.length() {
    let sol = res.pareto_solutions[i]
    assert_eq(sol.variables.length(), dim)
    for d in 0..<dim {
      assert_true(sol.variables[d] >= 0.0 && sol.variables[d] <= 1.0)
    }
    front_objs.push(sol.objectives)
  }
  // All returned pareto_solutions must be strictly non-dominated and duplicate-free
  assert_eq(
    @pareto.pareto_front_indices(front_objs).length(),
    front_objs.length(),
  )

  let true_front = @pareto.zdt1_front(200)
  let igdp = @pareto.igd_plus(front_objs, true_front)
  let hv = @pareto.hypervolume_2d(front_objs, ref_pt)
  assert_true(igdp < 0.08)
  assert_true(hv > 0.72)
  assert_true((res.hypervolume_history[80] - hv).abs() < 1.0e-12)
  assert_true(res.hypervolume_history[80] > res.hypervolume_history[0])
  assert_true(res.hypervolume_history[80] > res.hypervolume_history[10])
}

///|
test "NSGA-II converges on non-convex ZDT2 benchmark" {
  let dim = 10
  let bounds = @pareto.Bounds::new(Array::make(dim, 0.0), Array::make(dim, 1.0))
  let cfg = @pareto.Nsga2Config::default(
    dim,
    population_size=50,
    generations=80,
    seed=0x20261231UL,
  )
  let ref_pt = [1.1, 1.1]
  let res = @pareto.nsga2_optimize(
    bounds,
    @pareto.zdt2_evaluate,
    cfg,
    hv_ref_point=ref_pt,
  )
  assert_eq(res.generations, 80)
  assert_eq(res.evaluations, 81 * 50)
  assert_true(res.pareto_solutions.length() >= 20)

  let front_objs = res.pareto_solutions.map(fn(s) { s.objectives })
  let true_front = @pareto.zdt2_front(200)
  let igdp = @pareto.igd_plus(front_objs, true_front)
  let hv = @pareto.hypervolume_2d(front_objs, ref_pt)
  assert_true(igdp < 0.08)
  assert_true(hv > 0.45)
  assert_true(res.hypervolume_history[80] > res.hypervolume_history[0])
}

///|
test "NSGA-II optimizes mixed Maximize and Minimize objectives accurately" {
  // Analytical mixed-direction problem on [0, 1]^5:
  //   g(x)  = 1 + 4 * mean(x[1..5]) >= 1
  //   f0(x) = 10 * (1 - x[0]) / g(x)   (Maximize, Pareto range [0, 10])
  //   f1(x) = g(x) - sqrt(x[0])        (Minimize, Pareto range [0, 1])
  // True Pareto front at g = 1: f0 = 10*(1 - t), f1 = 1 - sqrt(t) for t in [0, 1].
  let dim = 5
  let bounds = @pareto.Bounds::new(Array::make(dim, 0.0), Array::make(dim, 1.0))
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let cfg = @pareto.Nsga2Config::default(
    dim,
    population_size=40,
    generations=60,
    seed=0x20261232UL,
    directions=dirs,
  )
  fn eval_mixed(x : Array[Double]) -> Array[Double] raise @pareto.ParetoError {
    @pareto.validate_point(x)
    let mut tail = 0.0
    for i in 1..<x.length() {
      tail = tail + x[i]
    }
    let g = 1.0 + 4.0 * tail / (x.length() - 1).to_double()
    let f0 = 10.0 * (1.0 - x[0]) / g
    let f1 = g - x[0].sqrt()
    [f0, f1]
  }
  let ref_pt = [-1.0, 1.5]
  let res = @pareto.nsga2_optimize(bounds, eval_mixed, cfg, hv_ref_point=ref_pt)
  assert_eq(res.generations, 60)
  assert_eq(res.evaluations, 61 * 40)
  assert_true(res.pareto_solutions.length() >= 15)

  let front_objs = res.pareto_solutions.map(fn(s) { s.objectives })
  let true_front = Array::makei(200, fn(i) {
    let t = i.to_double() / 199.0
    [10.0 * (1.0 - t), 1.0 - t.sqrt()]
  })
  let hv = @pareto.hypervolume_2d(front_objs, ref_pt, directions=dirs)
  let igdp = @pareto.igd_plus(front_objs, true_front, directions=dirs)
  assert_true(hv > 11.5)
  assert_true(igdp < 0.2)
  assert_true(res.hypervolume_history[60] > res.hypervolume_history[0])

  let mut max_f0 = -1.0 / 0.0
  let mut min_f1 = 1.0 / 0.0
  for i in 0..<front_objs.length() {
    if front_objs[i][0] > max_f0 {
      max_f0 = front_objs[i][0]
    }
    if front_objs[i][1] < min_f1 {
      min_f1 = front_objs[i][1]
    }
  }
  assert_true(max_f0 > 8.5)
  assert_true(min_f1 < 0.15)
}

///|
test "Nsga2AskTell matches nsga2_optimize exactly and validates protocol errors" {
  let dim = 8
  let bounds = @pareto.Bounds::new(Array::make(dim, 0.0), Array::make(dim, 1.0))
  let cfg = @pareto.Nsga2Config::default(
    dim,
    population_size=40,
    generations=40,
    seed=0xCAFEBABEUL,
  )
  let batch_res = @pareto.nsga2_optimize(bounds, @pareto.zdt1_evaluate, cfg)
  assert_eq(batch_res.hypervolume_history.length(), 0)

  let solver = @pareto.Nsga2AskTell::new(bounds, cfg)
  assert_eq(solver.generation(), 0)
  assert_eq(solver.evaluations(), 0)

  // pareto_front before first tell raises EmptyFront
  let early_front : Result[Array[@pareto.Solution], @pareto.ParetoError] = Ok(
    solver.pareto_front(),
  ) catch {
    e => Err(e)
  }
  assert_eq(early_front, Err(@pareto.EmptyFront))

  // Calling ask() repeatedly before tell() is idempotent
  let first_ask_a = solver.ask()
  let first_ask_b = solver.ask()
  assert_eq(first_ask_a, first_ask_b)

  // Mismatched batch size in tell() raises InvalidParameter without corrupting state
  let bad_tell : Result[Unit, @pareto.ParetoError] = Ok(
    solver.tell([[1.0, 1.0]]),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_tell is Err(@pareto.InvalidParameter(_)))
  assert_eq(solver.evaluations(), 0)

  for _step in 0..<=cfg.generations {
    let batch = solver.ask()
    let objs : Array[Array[Double]] = []
    for i in 0..<batch.length() {
      objs.push(@pareto.zdt1_evaluate(batch[i]))
    }
    solver.tell(objs)
  }
  assert_eq(solver.generation(), batch_res.generations)
  assert_eq(solver.evaluations(), batch_res.evaluations)
  assert_eq(solver.pareto_front(), batch_res.pareto_solutions)
  assert_eq(solver.population(), batch_res.population)

  // Invalid config parameters must be rejected
  let bad_pop : Result[@pareto.Nsga2Config, @pareto.ParetoError] = Ok(
    @pareto.Nsga2Config::default(dim, population_size=2),
  ) catch {
    e => Err(e)
  }
  assert_true(bad_pop is Err(@pareto.InvalidParameter(_)))
}
