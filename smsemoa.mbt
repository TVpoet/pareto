///|
/// Configuration parameters for the steady-state `(mu + 1)` SMS-EMOA optimizer.
#derive(Eq, Debug)
pub(all) struct SmsEmoaConfig {
  population_size : Int32
  generations : Int32
  ref_point : Array[Double]
  crossover_prob : Double
  eta_c : Double
  mutation_prob : Double
  eta_m : Double
  seed : UInt64
  directions : Array[Direction]?
}

///|
fn validate_smsemoa_config(
  config : SmsEmoaConfig,
) -> Array[Direction] raise ParetoError {
  if config.population_size < 4 {
    raise InvalidParameter("population_size must be >= 4")
  }
  if config.generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
  validate_point(config.ref_point)
  if config.crossover_prob.is_nan() ||
    config.crossover_prob.is_inf() ||
    config.crossover_prob < 0.0 ||
    config.crossover_prob > 1.0 {
    raise InvalidParameter("crossover_prob must be finite and in [0, 1]")
  }
  if config.eta_c.is_nan() || config.eta_c.is_inf() || config.eta_c < 0.0 {
    raise InvalidParameter("eta_c must be finite and non-negative")
  }
  if config.mutation_prob.is_nan() ||
    config.mutation_prob.is_inf() ||
    config.mutation_prob < 0.0 ||
    config.mutation_prob > 1.0 {
    raise InvalidParameter("mutation_prob must be finite and in [0, 1]")
  }
  if config.eta_m.is_nan() || config.eta_m.is_inf() || config.eta_m < 0.0 {
    raise InvalidParameter("eta_m must be finite and non-negative")
  }
  resolve_directions(config.ref_point.length(), config.directions)
}

///|
/// Construct a validated default `SmsEmoaConfig` for `n_vars` decision variables and hypervolume `ref_point`.
pub fn SmsEmoaConfig::default(
  n_vars : Int32,
  ref_point : Array[Double],
  population_size~ : Int32 = 30,
  generations~ : Int32 = 40,
  seed~ : UInt64 = 0x20261230UL,
  directions? : Array[Direction],
) -> SmsEmoaConfig raise ParetoError {
  if n_vars <= 0 {
    raise InvalidParameter("n_vars must be positive")
  }
  if population_size < 4 {
    raise InvalidParameter("population_size must be >= 4")
  }
  if generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
  validate_point(ref_point)
  let _ = resolve_directions(ref_point.length(), directions)
  let dirs_copy = match directions {
    None => None
    Some(d) => Some(d.copy())
  }
  {
    population_size,
    generations,
    ref_point: ref_point.copy(),
    crossover_prob: 0.9,
    eta_c: 20.0,
    mutation_prob: 1.0 / n_vars.to_double(),
    eta_m: 20.0,
    seed,
    directions: dirs_copy,
  }
}

///|
fn ref_overshoot_sq(norm_pt : Array[Double], nr : Array[Double]) -> Double {
  let mut acc = 0.0
  for j in 0..<norm_pt.length() {
    let over = norm_pt[j] - nr[j]
    if over > 0.0 {
      acc = acc + over * over
    }
  }
  acc
}

///|
fn ref_signed_sum(norm_pt : Array[Double], nr : Array[Double]) -> Double {
  let mut acc = 0.0
  for j in 0..<norm_pt.length() {
    acc = acc + (norm_pt[j] - nr[j])
  }
  acc
}

///|
fn smsemoa_tournament_pick(
  pop_ranks : Array[Int32],
  norm_objs : Array[Array[Double]],
  nr : Array[Double],
  rng : DeterministicRng,
) -> Int32 {
  let n = pop_ranks.length()
  let a = rng.next_int(n)
  let raw = rng.next_int(n - 1)
  let b = if raw >= a { raw + 1 } else { raw }
  if pop_ranks[a] < pop_ranks[b] {
    a
  } else if pop_ranks[b] < pop_ranks[a] {
    b
  } else {
    let ov_a = ref_overshoot_sq(norm_objs[a], nr)
    let ov_b = ref_overshoot_sq(norm_objs[b], nr)
    if ov_a < ov_b {
      a
    } else if ov_b < ov_a {
      b
    } else if rng.next_int(2) == 0 {
      a
    } else {
      b
    }
  }
}

///|
fn smsemoa_evict_index(
  pop_objs : Array[Array[Double]],
  norm_objs : Array[Array[Double]],
  ref_point : Array[Double],
  nr : Array[Double],
  dirs : Array[Direction],
) -> (Int32, Array[Int32]) raise ParetoError {
  let nds = non_dominated_sort(pop_objs, directions=dirs)
  let n_fronts = nds.fronts.length()
  let last_front = nds.fronts[n_fronts - 1]
  if last_front.length() == 1 {
    return (last_front[0], nds.ranks)
  }
  if n_fronts == 1 {
    let contribs = hypervolume_contributions(
      pop_objs,
      ref_point,
      directions=dirs,
    )
    let mut min_c = contribs[0]
    for i in 1..<contribs.length() {
      if contribs[i] < min_c {
        min_c = contribs[i]
      }
    }
    let tie_tol = min_c * 1.0e-12
    let tied : Array[Int32] = []
    for i in 0..<contribs.length() {
      if contribs[i] - min_c <= tie_tol {
        tied.push(i)
      }
    }
    if tied.length() == 1 {
      return (tied[0], nds.ranks)
    }
    let mut pool = tied
    if min_c == 0.0 {
      let mut max_ov = 0.0
      for k in 0..<tied.length() {
        let ov = ref_overshoot_sq(norm_objs[tied[k]], nr)
        if ov > max_ov {
          max_ov = ov
        }
      }
      if max_ov > 0.0 {
        let ov_tol = max_ov * 1.0e-12
        let ov_tied : Array[Int32] = []
        for k in 0..<tied.length() {
          let idx = tied[k]
          let ov = ref_overshoot_sq(norm_objs[idx], nr)
          if max_ov - ov <= ov_tol {
            ov_tied.push(idx)
          }
        }
        if ov_tied.length() == 1 {
          return (ov_tied[0], nds.ranks)
        }
        pool = ov_tied
      }
    }
    let cd = crowding_distance(pop_objs, directions=dirs)
    let mut worst = pool[0]
    let mut worst_cd = cd[worst]
    for k in 1..<pool.length() {
      let idx = pool[k]
      if cd[idx] < worst_cd || (cd[idx] == worst_cd && idx > worst) {
        worst = idx
        worst_cd = cd[idx]
      }
    }
    return (worst, nds.ranks)
  }
  // Multi-front case: evict member of worst front with highest domination count,
  // breaking ties by smallest per-front crowding distance, then reference overshoot.
  let total = norm_objs.length()
  let lf_len = last_front.length()
  let dom_counts = Array::make(lf_len, 0)
  let mut max_dom = -1
  for k in 0..<lf_len {
    let p = last_front[k]
    let np = norm_objs[p]
    let mut cnt = 0
    for j in 0..<total {
      if j != p && compare_min_raw(norm_objs[j], np) == Dominates {
        cnt = cnt + 1
      }
    }
    dom_counts[k] = cnt
    if cnt > max_dom {
      max_dom = cnt
    }
  }
  let most_dom_pos : Array[Int32] = []
  for k in 0..<lf_len {
    if dom_counts[k] == max_dom {
      most_dom_pos.push(k)
    }
  }
  if most_dom_pos.length() == 1 {
    return (last_front[most_dom_pos[0]], nds.ranks)
  }
  let front_objs = last_front.map(fn(idx) { pop_objs[idx] })
  let front_cd = crowding_distance(front_objs, directions=dirs)
  let init_pos = most_dom_pos[0]
  let mut worst_idx = last_front[init_pos]
  let mut worst_cd = front_cd[init_pos]
  let mut worst_ov = ref_overshoot_sq(norm_objs[worst_idx], nr)
  let mut worst_sum = ref_signed_sum(norm_objs[worst_idx], nr)
  for k in 1..<most_dom_pos.length() {
    let pos = most_dom_pos[k]
    let idx = last_front[pos]
    let cd_val = front_cd[pos]
    let ov_val = ref_overshoot_sq(norm_objs[idx], nr)
    let sum_val = ref_signed_sum(norm_objs[idx], nr)
    let is_worse = if cd_val < worst_cd {
      true
    } else if cd_val > worst_cd {
      false
    } else if ov_val > worst_ov {
      true
    } else if ov_val < worst_ov {
      false
    } else if sum_val > worst_sum {
      true
    } else if sum_val < worst_sum {
      false
    } else {
      idx > worst_idx
    }
    if is_worse {
      worst_idx = idx
      worst_cd = cd_val
      worst_ov = ov_val
      worst_sum = sum_val
    }
  }
  (worst_idx, nds.ranks)
}

///|
/// Run steady-state `(mu + 1)` SMS-EMOA (Beume, Naujoks & Emmerich, EJOR 2007)
/// using Deb's non-dominated sorting and exact exclusive hypervolume contributions
/// (`O(N log N)` 2D staircase, AVL 3D plane sweep, or WFG `limitSet` in higher dimensions).
pub fn smsemoa_optimize(
  bounds : Bounds,
  evaluate : (Array[Double]) -> Array[Double] raise ParetoError,
  config : SmsEmoaConfig,
) -> OptimizationResult raise ParetoError {
  validate_bounds(bounds)
  let dirs = validate_smsemoa_config(config)
  let dim = config.ref_point.length()
  let nr = normalize_point(config.ref_point, directions=dirs)
  let mu = config.population_size
  let init_vars = latin_hypercube_sample(bounds, mu, seed=config.seed)
  let rng = DeterministicRng::new(config.seed ^ 0x9E3779B97F4A7C15UL)
  let pop : Array[Solution] = []
  let norm_objs : Array[Array[Double]] = []
  for i in 0..<mu {
    let x = init_vars[i]
    let obj = evaluate(x)
    validate_point(obj)
    if obj.length() != dim {
      raise DimensionMismatch(expected=dim, actual=obj.length())
    }
    pop.push({ variables: x.copy(), objectives: obj.copy(), })
    norm_objs.push(normalize_point(obj, directions=dirs))
  }
  let init_objs = pop.map(fn(s) { s.objectives })
  let mut pop_ranks = non_dominated_sort(init_objs, directions=dirs).ranks
  let mut evaluations = mu
  let hypervolume_history : Array[Double] = [
    hypervolume(init_objs, config.ref_point, directions=dirs),
  ]
  for _gen in 0..<config.generations {
    for _step in 0..<mu {
      let p1 = smsemoa_tournament_pick(pop_ranks, norm_objs, nr, rng)
      let mut p2 = smsemoa_tournament_pick(pop_ranks, norm_objs, nr, rng)
      if p2 == p1 {
        let raw = rng.next_int(mu - 1)
        p2 = if raw >= p1 { raw + 1 } else { raw }
      }
      let (c1, c2) = sbx_crossover(
        pop[p1].variables,
        pop[p2].variables,
        bounds,
        config.crossover_prob,
        config.eta_c,
        rng,
      )
      let chosen = if rng.next_int(2) == 0 { c1 } else { c2 }
      let child_vars = polynomial_mutation(
        chosen,
        bounds,
        config.mutation_prob,
        config.eta_m,
        rng,
      )
      let child_obj = evaluate(child_vars)
      validate_point(child_obj)
      if child_obj.length() != dim {
        raise DimensionMismatch(expected=dim, actual=child_obj.length())
      }
      evaluations = evaluations + 1
      let child_norm = normalize_point(child_obj, directions=dirs)
      pop.push({ variables: child_vars, objectives: child_obj, })
      norm_objs.push(child_norm)
      let pop_objs = pop.map(fn(s) { s.objectives })
      let (evict_idx, ranks_plus) = smsemoa_evict_index(
        pop_objs,
        norm_objs,
        config.ref_point,
        nr,
        dirs,
      )
      let _ = pop.remove(evict_idx)
      let _ = norm_objs.remove(evict_idx)
      let _ = ranks_plus.remove(evict_idx)
      pop_ranks = ranks_plus
    }
    let gen_objs = pop.map(fn(s) { s.objectives })
    hypervolume_history.push(
      hypervolume(gen_objs, config.ref_point, directions=dirs),
    )
  }
  let pareto_solutions = extract_pareto_solutions(pop, config.directions)
  {
    pareto_solutions,
    population: pop,
    generations: config.generations,
    evaluations,
    hypervolume_history,
  }
}
