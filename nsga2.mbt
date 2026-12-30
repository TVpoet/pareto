///|
/// Configuration parameters for the NSGA-II multi-objective evolutionary algorithm.
#derive(Eq, Debug)
pub(all) struct Nsga2Config {
  population_size : Int32
  generations : Int32
  crossover_prob : Double
  eta_c : Double
  mutation_prob : Double
  eta_m : Double
  seed : UInt64
  directions : Array[Direction]?
}

///|
/// Validate `Nsga2Config` hyperparameters and box bounds.
fn validate_nsga2_config(
  bounds : Bounds,
  config : Nsga2Config,
) -> Unit raise ParetoError {
  validate_bounds(bounds)
  if config.population_size < 4 {
    raise InvalidParameter("population_size must be >= 4")
  }
  if config.generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
  if config.crossover_prob.is_nan() ||
    config.crossover_prob.is_inf() ||
    config.crossover_prob < 0.0 ||
    config.crossover_prob > 1.0 {
    raise InvalidParameter("crossover_prob must be finite and in [0.0, 1.0]")
  }
  if config.eta_c.is_nan() || config.eta_c.is_inf() || config.eta_c < 0.0 {
    raise InvalidParameter("eta_c must be finite and non-negative")
  }
  if config.mutation_prob.is_nan() ||
    config.mutation_prob.is_inf() ||
    config.mutation_prob < 0.0 ||
    config.mutation_prob > 1.0 {
    raise InvalidParameter("mutation_prob must be finite and in [0.0, 1.0]")
  }
  if config.eta_m.is_nan() || config.eta_m.is_inf() || config.eta_m < 0.0 {
    raise InvalidParameter("eta_m must be finite and non-negative")
  }
  match config.directions {
    Some(dirs) => if dirs.is_empty() { raise EmptyObjectives }
    None => ()
  }
}

///|
/// Construct a standard NSGA-II configuration with `crossover_prob = 0.9`, `eta_c = 15.0`,
/// `mutation_prob = 1 / n_vars`, and `eta_m = 20.0`.
pub fn Nsga2Config::default(
  n_vars : Int32,
  population_size~ : Int32 = 40,
  generations~ : Int32 = 50,
  seed~ : UInt64 = 0x20261230UL,
  directions? : Array[Direction],
) -> Nsga2Config raise ParetoError {
  if n_vars <= 0 {
    raise InvalidParameter("n_vars must be positive")
  }
  if population_size < 4 {
    raise InvalidParameter("population_size must be >= 4")
  }
  if generations < 0 {
    raise InvalidParameter("generations must be non-negative")
  }
  let copied_dirs = match directions {
    None => None
    Some(dirs) => {
      if dirs.is_empty() {
        raise EmptyObjectives
      }
      Some(dirs.copy())
    }
  }
  {
    population_size,
    generations,
    crossover_prob: 0.9,
    eta_c: 15.0,
    mutation_prob: 1.0 / n_vars.to_double(),
    eta_m: 20.0,
    seed,
    directions: copied_dirs,
  }
}

///|
/// Stateful ask-tell NSGA-II solver enabling external, parallel, or simulator-driven evaluation loops.
pub struct Nsga2AskTell {
  bounds : Bounds
  config : Nsga2Config
  rng : DeterministicRng
  mut population : Array[Solution]
  mut ranks : Array[Int32]
  mut crowding : Array[Double]
  mut pending : Array[Array[Double]]
  mut gen : Int32
  mut eval_count : Int32
  mut obj_dim : Int32
}

///|
/// Initialize an ask-tell NSGA-II instance seeded with a Latin Hypercube initial population.
pub fn Nsga2AskTell::new(
  bounds : Bounds,
  config : Nsga2Config,
) -> Nsga2AskTell raise ParetoError {
  validate_nsga2_config(bounds, config)
  let copied_bounds : Bounds = {
    lower: bounds.lower.copy(),
    upper: bounds.upper.copy(),
  }
  let copied_dirs = match config.directions {
    None => None
    Some(dirs) => Some(dirs.copy())
  }
  let copied_config : Nsga2Config = {
    population_size: config.population_size,
    generations: config.generations,
    crossover_prob: config.crossover_prob,
    eta_c: config.eta_c,
    mutation_prob: config.mutation_prob,
    eta_m: config.eta_m,
    seed: config.seed,
    directions: copied_dirs,
  }
  let initial_batch = latin_hypercube_sample(
    copied_bounds,
    copied_config.population_size,
    seed=copied_config.seed,
  )
  let obj_dim = match copied_config.directions {
    None => -1
    Some(dirs) => dirs.length()
  }
  {
    bounds: copied_bounds,
    config: copied_config,
    rng: DeterministicRng::new(config.seed ^ 0x9E3779B97F4A7C15UL),
    population: [],
    ranks: [],
    crowding: [],
    pending: initial_batch,
    gen: 0,
    eval_count: 0,
    obj_dim,
  }
}

///|
/// Crowded-comparison binary tournament selection over `(ranks, crowding)`.
fn binary_tournament(
  ranks : Array[Int32],
  crowding : Array[Double],
  rng : DeterministicRng,
) -> Int32 {
  let n = ranks.length()
  let a = rng.next_int(n)
  let b = if n > 1 {
    let raw = rng.next_int(n - 1)
    if raw >= a {
      raw + 1
    } else {
      raw
    }
  } else {
    a
  }
  if ranks[a] < ranks[b] {
    a
  } else if ranks[b] < ranks[a] {
    b
  } else if crowding[a] > crowding[b] {
    a
  } else if crowding[b] > crowding[a] {
    b
  } else if rng.next_unit() < 0.5 {
    a
  } else {
    b
  }
}

///|
/// Compute per-individual non-dominated rank and intra-front crowding distance.
fn assign_rank_and_crowding(
  pop : Array[Solution],
  directions : Array[Direction]?,
) -> (Array[Int32], Array[Double]) raise ParetoError {
  let n = pop.length()
  let objs : Array[Array[Double]] = []
  for i in 0..<n {
    objs.push(pop[i].objectives)
  }
  let nds = non_dominated_sort(objs, directions?)
  let cd = Array::make(n, 0.0)
  for f in 0..<nds.fronts.length() {
    let front_idxs = nds.fronts[f]
    let front_objs : Array[Array[Double]] = []
    for k in 0..<front_idxs.length() {
      front_objs.push(objs[front_idxs[k]])
    }
    let front_cd = crowding_distance(front_objs, directions?)
    for k in 0..<front_idxs.length() {
      cd[front_idxs[k]] = front_cd[k]
    }
  }
  (nds.ranks, cd)
}

///|
/// Elitist `(mu + mu)` NSGA-II environmental selection returning `(survivors, ranks, crowding)`.
fn environmental_select(
  combined : Array[Solution],
  pop_size : Int32,
  directions : Array[Direction]?,
) -> (Array[Solution], Array[Int32], Array[Double]) raise ParetoError {
  let objs : Array[Array[Double]] = []
  for i in 0..<combined.length() {
    objs.push(combined[i].objectives)
  }
  let nds = non_dominated_sort(objs, directions?)
  let next_pop : Array[Solution] = []
  let next_ranks : Array[Int32] = []
  let next_cd : Array[Double] = []
  for f in 0..<nds.fronts.length() {
    let front_idxs = nds.fronts[f]
    let front_objs : Array[Array[Double]] = []
    for k in 0..<front_idxs.length() {
      front_objs.push(objs[front_idxs[k]])
    }
    let front_cd = crowding_distance(front_objs, directions?)
    if next_pop.length() + front_idxs.length() <= pop_size {
      for k in 0..<front_idxs.length() {
        let idx = front_idxs[k]
        next_pop.push(combined[idx])
        next_ranks.push(f)
        next_cd.push(front_cd[k])
      }
      if next_pop.length() == pop_size {
        break
      }
    } else {
      let need = pop_size - next_pop.length()
      let order = Array::makei(front_idxs.length(), fn(i) { i })
      order.sort_by(fn(a, b) {
        let ca = front_cd[a]
        let cb = front_cd[b]
        if ca > cb {
          -1
        } else if ca < cb {
          1
        } else if a < b {
          -1
        } else if a > b {
          1
        } else {
          0
        }
      })
      let kept_objs : Array[Array[Double]] = []
      let kept_sols : Array[Solution] = []
      for k in 0..<need {
        let local_idx = order[k]
        let sol = combined[front_idxs[local_idx]]
        kept_sols.push(sol)
        kept_objs.push(sol.objectives)
      }
      let kept_cd = crowding_distance(kept_objs, directions?)
      for k in 0..<need {
        next_pop.push(kept_sols[k])
        next_ranks.push(f)
        next_cd.push(kept_cd[k])
      }
      break
    }
  }
  (next_pop, next_ranks, next_cd)
}

///|
/// Return the next batch of candidate decision vectors to evaluate.
/// Repeated calls before `tell` return defensive copies of the same pending batch.
pub fn Nsga2AskTell::ask(self : Nsga2AskTell) -> Array[Array[Double]] {
  if self.pending.is_empty() && !self.population.is_empty() {
    let pop_size = self.config.population_size
    let pop_len = self.population.length()
    let offspring : Array[Array[Double]] = []
    while offspring.length() < pop_size {
      let p1_idx = binary_tournament(self.ranks, self.crowding, self.rng)
      let mut p2_idx = binary_tournament(self.ranks, self.crowding, self.rng)
      if pop_len > 1 && p2_idx == p1_idx {
        p2_idx = binary_tournament(self.ranks, self.crowding, self.rng)
      }
      let (c1, c2) = sbx_crossover_raw(
        self.population[p1_idx].variables,
        self.population[p2_idx].variables,
        self.bounds,
        self.config.crossover_prob,
        self.config.eta_c,
        self.rng,
      )
      offspring.push(
        polynomial_mutation_raw(
          c1,
          self.bounds,
          self.config.mutation_prob,
          self.config.eta_m,
          self.rng,
        ),
      )
      if offspring.length() < pop_size {
        offspring.push(
          polynomial_mutation_raw(
            c2,
            self.bounds,
            self.config.mutation_prob,
            self.config.eta_m,
            self.rng,
          ),
        )
      }
    }
    self.pending = offspring
  }
  let out : Array[Array[Double]] = []
  for i in 0..<self.pending.length() {
    out.push(self.pending[i].copy())
  }
  out
}

///|
/// Submit evaluated objective vectors corresponding to the most recent `ask` batch
/// and advance the NSGA-II population via elitist `(mu + mu)` environmental selection.
pub fn Nsga2AskTell::tell(
  self : Nsga2AskTell,
  objectives : Array[Array[Double]],
) -> Unit raise ParetoError {
  if self.pending.is_empty() {
    raise InvalidParameter(
      "no pending candidate batch; call ask() before tell()",
    )
  }
  if objectives.length() != self.pending.length() {
    raise InvalidParameter(
      "objectives length \{objectives.length()} must match pending batch size \{self.pending.length()}",
    )
  }
  let directions = self.config.directions
  let _ = normalize_matrix(objectives, directions?)
  let dim = objectives[0].length()
  if self.obj_dim > 0 && dim != self.obj_dim {
    raise DimensionMismatch(expected=self.obj_dim, actual=dim)
  }
  let batch_solutions : Array[Solution] = []
  for i in 0..<objectives.length() {
    batch_solutions.push({
      variables: self.pending[i].copy(),
      objectives: objectives[i].copy(),
    })
  }
  if self.population.is_empty() {
    let (ranks, cd) = assign_rank_and_crowding(batch_solutions, directions)
    self.population = batch_solutions
    self.ranks = ranks
    self.crowding = cd
    self.obj_dim = dim
    self.eval_count = self.eval_count + batch_solutions.length()
    self.pending = []
  } else {
    let combined : Array[Solution] = []
    for i in 0..<self.population.length() {
      combined.push(self.population[i])
    }
    for i in 0..<batch_solutions.length() {
      combined.push(batch_solutions[i])
    }
    let (next_pop, next_ranks, next_cd) = environmental_select(
      combined,
      self.config.population_size,
      directions,
    )
    self.population = next_pop
    self.ranks = next_ranks
    self.crowding = next_cd
    self.eval_count = self.eval_count + batch_solutions.length()
    self.gen = self.gen + 1
    self.pending = []
  }
}

///|
/// Return defensive copies of the current Rank-0 Pareto-optimal solutions.
pub fn Nsga2AskTell::pareto_front(
  self : Nsga2AskTell,
) -> Array[Solution] raise ParetoError {
  extract_pareto_solutions(self.population, self.config.directions)
}

///|
/// Return defensive copies of all solutions currently held in the population.
pub fn Nsga2AskTell::population(self : Nsga2AskTell) -> Array[Solution] {
  let out : Array[Solution] = []
  for i in 0..<self.population.length() {
    let s = self.population[i]
    out.push({ variables: s.variables.copy(), objectives: s.objectives.copy(), })
  }
  out
}

///|
/// Number of completed evolutionary generations (0 after initial population evaluation).
pub fn Nsga2AskTell::generation(self : Nsga2AskTell) -> Int32 {
  self.gen
}

///|
/// Total number of objective evaluations submitted via `tell`.
pub fn Nsga2AskTell::evaluations(self : Nsga2AskTell) -> Int32 {
  self.eval_count
}

///|
/// Helper returning objective matrix of current population for hypervolume history tracking.
fn Nsga2AskTell::objectives_matrix_internal(
  self : Nsga2AskTell,
) -> Array[Array[Double]] {
  let out : Array[Array[Double]] = []
  for i in 0..<self.population.length() {
    out.push(self.population[i].objectives)
  }
  out
}

///|
/// Run the complete NSGA-II (Deb et al., IEEE TEVC 2002) multi-objective evolutionary optimizer
/// over continuous `bounds` using Latin Hypercube initialization, crowded binary tournament
/// selection, SBX crossover, polynomial mutation, and elitist `(mu + mu)` selection.
/// When `hv_ref_point` is provided, records exact per-generation hypervolume in `hypervolume_history`.
pub fn nsga2_optimize(
  bounds : Bounds,
  evaluate : (Array[Double]) -> Array[Double] raise ParetoError,
  config : Nsga2Config,
  hv_ref_point? : Array[Double],
) -> OptimizationResult raise ParetoError {
  let solver = Nsga2AskTell::new(bounds, config)
  match hv_ref_point {
    Some(ref_pt) => {
      validate_point(ref_pt)
      match config.directions {
        Some(dirs) =>
          if ref_pt.length() != dirs.length() {
            raise DimensionMismatch(
              expected=dirs.length(),
              actual=ref_pt.length(),
            )
          }
        None => ()
      }
    }
    None => ()
  }
  let directions = config.directions
  let hv_history : Array[Double] = []
  for _step in 0..<=config.generations {
    let batch = solver.ask()
    let objs : Array[Array[Double]] = []
    for i in 0..<batch.length() {
      objs.push(evaluate(batch[i]))
    }
    solver.tell(objs)
    match hv_ref_point {
      Some(ref_pt) => {
        let pop_objs = solver.objectives_matrix_internal()
        hv_history.push(hypervolume(pop_objs, ref_pt, directions?))
      }
      None => ()
    }
  }
  {
    pareto_solutions: solver.pareto_front(),
    population: solver.population(),
    generations: solver.generation(),
    evaluations: solver.evaluations(),
    hypervolume_history: hv_history,
  }
}
