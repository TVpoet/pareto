///|
/// Scalarizing decomposition function used by MOEA/D subproblems.
#derive(Eq, Debug)
pub(all) enum DecompositionMethod {
  Tchebycheff
  Pbi(theta~ : Double)
  WeightedSum
}

///|
/// Configuration parameters for the MOEA/D decomposition-based multi-objective optimizer.
#derive(Eq, Debug)
pub(all) struct MoeadConfig {
  n_objectives : Int32
  divisions : Int32
  neighbor_size : Int32
  generations : Int32
  decomposition : DecompositionMethod
  crossover_prob : Double
  eta_c : Double
  mutation_prob : Double
  eta_m : Double
  delta_neighbor_prob : Double
  max_replace : Int32
  seed : UInt64
  directions : Array[Direction]?
}

///|
fn validate_moead_decomposition(
  decomposition : DecompositionMethod,
) -> Unit raise ParetoError {
  match decomposition {
    Tchebycheff | WeightedSum => ()
    Pbi(theta~) =>
      if theta.is_nan() || theta.is_inf() || theta < 0.0 {
        raise InvalidParameter(
          "PBI penalty theta must be finite and non-negative",
        )
      }
  }
}

///|
fn validate_moead_config(
  config : MoeadConfig,
) -> Array[Direction] raise ParetoError {
  if config.n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  if config.divisions < 1 {
    raise InvalidParameter("divisions must be >= 1")
  }
  if config.neighbor_size <= 0 {
    raise InvalidParameter("neighbor_size must be positive")
  }
  if config.generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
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
  if config.delta_neighbor_prob.is_nan() ||
    config.delta_neighbor_prob.is_inf() ||
    config.delta_neighbor_prob < 0.0 ||
    config.delta_neighbor_prob > 1.0 {
    raise InvalidParameter("delta_neighbor_prob must be finite and in [0, 1]")
  }
  if config.max_replace <= 0 {
    raise InvalidParameter("max_replace must be positive")
  }
  validate_moead_decomposition(config.decomposition)
  resolve_directions(config.n_objectives, config.directions)
}

///|
/// Construct a validated default `MoeadConfig` for `n_vars` decision variables and `n_objectives` objectives
/// using Das-Dennis simplex weight divisions.
pub fn MoeadConfig::default(
  n_vars : Int32,
  n_objectives : Int32,
  divisions : Int32,
  generations~ : Int32 = 60,
  decomposition~ : DecompositionMethod = Tchebycheff,
  seed~ : UInt64 = 0x20261230UL,
  directions? : Array[Direction],
) -> MoeadConfig raise ParetoError {
  if n_vars <= 0 {
    raise InvalidParameter("n_vars must be positive")
  }
  if n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  if divisions < 1 {
    raise InvalidParameter("divisions must be >= 1")
  }
  if generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
  validate_moead_decomposition(decomposition)
  let _ = resolve_directions(n_objectives, directions)
  let n_weights = simplex_lattice_weights(n_objectives, divisions).length()
  let third = n_weights / 3
  let raw_t = if third < 6 { 6 } else if third > 20 { 20 } else { third }
  let neighbor_size = if raw_t > n_weights { n_weights } else { raw_t }
  let dirs_copy = match directions {
    None => None
    Some(d) => Some(d.copy())
  }
  {
    n_objectives,
    divisions,
    neighbor_size,
    generations,
    decomposition,
    crossover_prob: 0.9,
    eta_c: 15.0,
    mutation_prob: 1.0 / n_vars.to_double(),
    eta_m: 20.0,
    delta_neighbor_prob: 0.9,
    max_replace: 2,
    seed,
    directions: dirs_copy,
  }
}

///|
fn moead_build_neighbors(
  weights : Array[Array[Double]],
  neighbor_size : Int32,
) -> Array[Array[Int32]] {
  let n = weights.length()
  let dim = weights[0].length()
  let t = if neighbor_size < n { neighbor_size } else { n }
  let neighbors : Array[Array[Int32]] = []
  for i in 0..<n {
    let wi = weights[i]
    let dists = Array::make(n, 0.0)
    for j in 0..<n {
      let wj = weights[j]
      let mut sum_sq = 0.0
      for m in 0..<dim {
        let d = wi[m] - wj[m]
        sum_sq = sum_sq + d * d
      }
      dists[j] = sum_sq
    }
    let order = Array::makei(n, fn(j) { j })
    order.sort_by(fn(a, b) {
      if dists[a] < dists[b] {
        -1
      } else if dists[a] > dists[b] {
        1
      } else if a < b {
        -1
      } else if a > b {
        1
      } else {
        0
      }
    })
    let neigh : Array[Int32] = []
    for k in 0..<t {
      neigh.push(order[k])
    }
    neighbors.push(neigh)
  }
  neighbors
}

///|
fn moead_scalarize(
  norm_obj : Array[Double],
  weight : Array[Double],
  ideal : Array[Double],
  decomposition : DecompositionMethod,
) -> Double {
  let dim = norm_obj.length()
  let eps_w = 1.0e-6
  match decomposition {
    Tchebycheff => {
      let mut max_val = -1.0 / 0.0
      for j in 0..<dim {
        let wj = if weight[j] > eps_w { weight[j] } else { eps_w }
        let term = wj * (norm_obj[j] - ideal[j]).abs()
        if term > max_val {
          max_val = term
        }
      }
      max_val
    }
    Pbi(theta~) => {
      let mut norm_w_sq = 0.0
      let mut dot = 0.0
      for j in 0..<dim {
        let wj = weight[j]
        norm_w_sq = norm_w_sq + wj * wj
        dot = dot + (norm_obj[j] - ideal[j]) * wj
      }
      let norm_w = norm_w_sq.sqrt()
      let d1 = dot.abs() / norm_w
      let mut d2_sq = 0.0
      for j in 0..<dim {
        let diff = norm_obj[j] - ideal[j] - d1 * (weight[j] / norm_w)
        d2_sq = d2_sq + diff * diff
      }
      d1 + theta * d2_sq.sqrt()
    }
    WeightedSum => {
      let mut sum = 0.0
      for j in 0..<dim {
        let wj = if weight[j] > eps_w { weight[j] } else { eps_w }
        sum = sum + wj * (norm_obj[j] - ideal[j])
      }
      sum
    }
  }
}

///|
fn moead_pick_partner(
  current : Int32,
  pool : Array[Int32],
  n_pop : Int32,
  rng : DeterministicRng,
) -> Int32 {
  let plen = pool.length()
  if plen >= 2 {
    let pick = pool[rng.next_int(plen)]
    if pick != current {
      return pick
    }
    let alt = pool[rng.next_int(plen)]
    if alt != current {
      return alt
    }
    for k in 0..<plen {
      if pool[k] != current {
        return pool[k]
      }
    }
  }
  if n_pop >= 2 {
    let raw = rng.next_int(n_pop - 1)
    if raw >= current {
      raw + 1
    } else {
      raw
    }
  } else {
    current
  }
}

///|
/// Run MOEA/D (Zhang & Li, IEEE TEVC 2007) with Das-Dennis simplex weight decomposition,
/// mixed-direction canonical normalization, live ideal point tracking, neighborhood mating,
/// SBX/polynomial reproduction, and bounded neighbor replacement.
pub fn moead_optimize(
  bounds : Bounds,
  evaluate : (Array[Double]) -> Array[Double] raise ParetoError,
  config : MoeadConfig,
  hv_ref_point? : Array[Double],
) -> OptimizationResult raise ParetoError {
  validate_bounds(bounds)
  let dirs = validate_moead_config(config)
  let m = config.n_objectives
  match hv_ref_point {
    None => ()
    Some(rp) => {
      validate_point(rp)
      if rp.length() != m {
        raise DimensionMismatch(expected=m, actual=rp.length())
      }
    }
  }
  let weights = simplex_lattice_weights(m, config.divisions)
  let n_pop = weights.length()
  let neighbors = moead_build_neighbors(weights, config.neighbor_size)
  let init_vars = latin_hypercube_sample(bounds, n_pop, seed=config.seed)
  let rng = DeterministicRng::new(config.seed ^ 0x9E3779B97F4A7C15UL)
  let pop : Array[Solution] = []
  let norm_objs : Array[Array[Double]] = []
  for i in 0..<n_pop {
    let x = init_vars[i]
    let obj = evaluate(x)
    validate_point(obj)
    if obj.length() != m {
      raise DimensionMismatch(expected=m, actual=obj.length())
    }
    let norm = normalize_point(obj, directions=dirs)
    pop.push({ variables: x.copy(), objectives: obj.copy(), })
    norm_objs.push(norm)
  }
  let ideal = norm_objs[0].copy()
  for i in 1..<n_pop {
    for j in 0..<m {
      if norm_objs[i][j] < ideal[j] {
        ideal[j] = norm_objs[i][j]
      }
    }
  }
  let all_indices = Array::makei(n_pop, fn(i) { i })
  let mut evaluations = n_pop
  let hypervolume_history : Array[Double] = []
  match hv_ref_point {
    None => ()
    Some(rp) => {
      let init_objs = pop.map(fn(s) { s.objectives })
      hypervolume_history.push(hypervolume(init_objs, rp, directions=dirs))
    }
  }
  for _gen in 0..<config.generations {
    let sub_order = Array::makei(n_pop, fn(i) { i })
    for k in 0..<n_pop {
      let swap_idx = k + rng.next_int(n_pop - k)
      let tmp = sub_order[k]
      sub_order[k] = sub_order[swap_idx]
      sub_order[swap_idx] = tmp
    }
    for ord_pos in 0..<n_pop {
      let i = sub_order[ord_pos]
      let use_neighbors = rng.next_unit() < config.delta_neighbor_prob
      let pool = if use_neighbors { neighbors[i] } else { all_indices }
      let p2 = moead_pick_partner(i, pool, n_pop, rng)
      let (c1, c2) = sbx_crossover(
        pop[i].variables,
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
      if child_obj.length() != m {
        raise DimensionMismatch(expected=m, actual=child_obj.length())
      }
      evaluations = evaluations + 1
      let child_norm = normalize_point(child_obj, directions=dirs)
      for j in 0..<m {
        if child_norm[j] < ideal[j] {
          ideal[j] = child_norm[j]
        }
      }
      let candidates = pool.copy()
      let cand_len = candidates.length()
      let mut replaced = 0
      for k in 0..<cand_len {
        let swap_idx = k + rng.next_int(cand_len - k)
        let j = candidates[swap_idx]
        candidates[swap_idx] = candidates[k]
        let g_new = moead_scalarize(
          child_norm,
          weights[j],
          ideal,
          config.decomposition,
        )
        let g_old = moead_scalarize(
          norm_objs[j],
          weights[j],
          ideal,
          config.decomposition,
        )
        if g_new < g_old {
          pop[j] = {
            variables: child_vars.copy(),
            objectives: child_obj.copy(),
          }
          norm_objs[j] = child_norm.copy()
          replaced = replaced + 1
          if replaced >= config.max_replace {
            break
          }
        }
      }
    }
    match hv_ref_point {
      None => ()
      Some(rp) => {
        let objs = pop.map(fn(s) { s.objectives })
        hypervolume_history.push(hypervolume(objs, rp, directions=dirs))
      }
    }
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
