///|
/// Axis-aligned decision-variable box bounds `[lower[i], upper[i]]` for continuous optimization.
#derive(Eq, Debug)
pub(all) struct Bounds {
  lower : Array[Double]
  upper : Array[Double]
}

///|
/// Validate decision-space box bounds for non-emptiness, matching dimensions, finiteness, and ordering.
fn validate_bounds(bounds : Bounds) -> Unit raise ParetoError {
  if bounds.lower.is_empty() {
    raise InvalidParameter("decision bounds must not be empty")
  }
  if bounds.lower.length() != bounds.upper.length() {
    raise DimensionMismatch(
      expected=bounds.lower.length(),
      actual=bounds.upper.length(),
    )
  }
  for i in 0..<bounds.lower.length() {
    let lo = bounds.lower[i]
    let hi = bounds.upper[i]
    if lo.is_nan() || lo.is_inf() || hi.is_nan() || hi.is_inf() {
      raise InvalidParameter("bounds component at index \{i} must be finite")
    }
    if lo > hi {
      raise InvalidParameter(
        "lower bound exceeds upper bound at index \{i}: \{lo} > \{hi}",
      )
    }
  }
}

///|
/// Construct validated continuous box bounds `[lower[i], upper[i]]` with defensive copies.
pub fn Bounds::new(
  lower : Array[Double],
  upper : Array[Double],
) -> Bounds raise ParetoError {
  let candidate : Bounds = { lower: lower.copy(), upper: upper.copy(), }
  validate_bounds(candidate)
  candidate
}

///|
/// Number of decision variables spanned by `self`.
pub fn Bounds::dim(self : Bounds) -> Int32 {
  self.lower.length()
}

///|
/// Evaluated decision vector paired with its objective vector in original objective coordinates.
#derive(Eq, Debug)
pub(all) struct Solution {
  variables : Array[Double]
  objectives : Array[Double]
}

///|
/// Output summary of a multi-objective evolutionary optimization run.
#derive(Eq, Debug)
pub(all) struct OptimizationResult {
  pareto_solutions : Array[Solution]
  population : Array[Solution]
  generations : Int32
  evaluations : Int32
  hypervolume_history : Array[Double]
}

///|
/// Deterministic cross-backend pseudo-random number generator (`xorshift64*` seeded via SplitMix64).
pub struct DeterministicRng {
  mut state : UInt64
}

///|
/// Create a deterministic PRNG from `seed`, mapping `0UL` and degenerate seeds to a non-zero state.
pub fn DeterministicRng::new(seed : UInt64) -> DeterministicRng {
  let base = if seed == 0UL { 0x9E3779B97F4A7C15UL } else { seed }
  let mut z = base + 0x9E3779B97F4A7C15UL
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  z = z ^ (z >> 31)
  let state = if z == 0UL { 0x9E3779B97F4A7C15UL } else { z }
  { state, }
}

///|
fn DeterministicRng::next_u64(self : DeterministicRng) -> UInt64 {
  let mut x = self.state
  x = x ^ (x >> 12)
  x = x ^ (x << 25)
  x = x ^ (x >> 27)
  self.state = x
  x * 2685821657736338717UL
}

///|
/// Sample a uniform 53-bit floating-point number in `[0.0, 1.0)`.
pub fn DeterministicRng::next_unit(self : DeterministicRng) -> Double {
  let bits = self.next_u64() >> 11
  bits.to_double() / 9007199254740992.0
}

///|
/// Sample a uniform integer in `0..<bound` (returns `0` when `bound <= 1`).
pub fn DeterministicRng::next_int(
  self : DeterministicRng,
  bound : Int32,
) -> Int32 {
  if bound <= 1 {
    return 0
  }
  let idx = (self.next_unit() * bound.to_double()).floor().to_int()
  if idx < 0 {
    0
  } else if idx >= bound {
    bound - 1
  } else {
    idx
  }
}

///|
/// Clamp `x` to the closed interval `[lo, hi]`, replacing NaN with the midpoint.
fn clamp_to_bounds(x : Double, lo : Double, hi : Double) -> Double {
  if x.is_nan() {
    0.5 * (lo + hi)
  } else if x < lo {
    lo
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
/// Extract defensive copies of the Rank-0 Pareto-optimal solutions from `pop`.
fn extract_pareto_solutions(
  pop : Array[Solution],
  directions : Array[Direction]?,
) -> Array[Solution] raise ParetoError {
  let objs : Array[Array[Double]] = []
  for i in 0..<pop.length() {
    objs.push(pop[i].objectives)
  }
  let idxs = pareto_front_indices(objs, directions?)
  let out : Array[Solution] = []
  for i in 0..<idxs.length() {
    let s = pop[idxs[i]]
    out.push({ variables: s.variables.copy(), objectives: s.objectives.copy(), })
  }
  out
}

///|
/// Generate `n_samples` stratified Latin Hypercube samples uniformly distributed across `bounds`.
/// Each decision dimension is partitioned into `n_samples` equal strata containing exactly one sample.
pub fn latin_hypercube_sample(
  bounds : Bounds,
  n_samples : Int32,
  seed~ : UInt64 = 0x20261230UL,
) -> Array[Array[Double]] raise ParetoError {
  validate_bounds(bounds)
  if n_samples <= 0 {
    raise InvalidParameter("n_samples must be positive")
  }
  let dim = bounds.dim()
  let rng = DeterministicRng::new(seed)
  let samples : Array[Array[Double]] = Array::makei(n_samples, fn(_) {
    Array::make(dim, 0.0)
  })
  let denom = n_samples.to_double()
  for j in 0..<dim {
    let perm = Array::makei(n_samples, fn(i) { i })
    let mut k = n_samples - 1
    while k > 0 {
      let swap_idx = rng.next_int(k + 1)
      let tmp = perm[k]
      perm[k] = perm[swap_idx]
      perm[swap_idx] = tmp
      k = k - 1
    }
    let lo = bounds.lower[j]
    let hi = bounds.upper[j]
    let span = hi - lo
    for i in 0..<n_samples {
      let u = rng.next_unit()
      let frac = (perm[i].to_double() + u) / denom
      samples[i][j] = clamp_to_bounds(lo + frac * span, lo, hi)
    }
  }
  samples
}

///|
/// Internal non-raising bounded Simulated Binary Crossover (Deb & Agrawal, 1995)
/// assuming pre-validated inputs and bounds.
fn sbx_crossover_raw(
  p1 : Array[Double],
  p2 : Array[Double],
  bounds : Bounds,
  crossover_prob : Double,
  eta_c : Double,
  rng : DeterministicRng,
) -> (Array[Double], Array[Double]) {
  let dim = bounds.dim()
  let c1 = Array::make(dim, 0.0)
  let c2 = Array::make(dim, 0.0)
  for i in 0..<dim {
    c1[i] = clamp_to_bounds(p1[i], bounds.lower[i], bounds.upper[i])
    c2[i] = clamp_to_bounds(p2[i], bounds.lower[i], bounds.upper[i])
  }
  if rng.next_unit() >= crossover_prob {
    return (c1, c2)
  }
  let inv_eta = 1.0 / (eta_c + 1.0)
  for i in 0..<dim {
    if rng.next_unit() <= 0.5 {
      let x1 = c1[i]
      let x2 = c2[i]
      let xl = bounds.lower[i]
      let xu = bounds.upper[i]
      if (x1 - x2).abs() > 1.0e-14 && xu > xl {
        let y1 = if x1 < x2 { x1 } else { x2 }
        let y2 = if x1 < x2 { x2 } else { x1 }
        let delta = y2 - y1
        let u = rng.next_unit()

        let beta1 = 1.0 + 2.0 * (y1 - xl) / delta
        let alpha1 = if beta1.is_inf() {
          2.0
        } else {
          2.0 - @math.pow(beta1, -(eta_c + 1.0))
        }
        let beta_q1 = if u <= 1.0 / alpha1 {
          @math.pow(u * alpha1, inv_eta)
        } else {
          let denom = 2.0 - u * alpha1
          let safe_denom = if denom < 1.0e-15 { 1.0e-15 } else { denom }
          @math.pow(1.0 / safe_denom, inv_eta)
        }
        let v1 = clamp_to_bounds(0.5 * (y1 + y2 - beta_q1 * delta), xl, xu)

        let beta2 = 1.0 + 2.0 * (xu - y2) / delta
        let alpha2 = if beta2.is_inf() {
          2.0
        } else {
          2.0 - @math.pow(beta2, -(eta_c + 1.0))
        }
        let beta_q2 = if u <= 1.0 / alpha2 {
          @math.pow(u * alpha2, inv_eta)
        } else {
          let denom = 2.0 - u * alpha2
          let safe_denom = if denom < 1.0e-15 { 1.0e-15 } else { denom }
          @math.pow(1.0 / safe_denom, inv_eta)
        }
        let v2 = clamp_to_bounds(0.5 * (y1 + y2 + beta_q2 * delta), xl, xu)

        if rng.next_unit() <= 0.5 {
          c1[i] = v2
          c2[i] = v1
        } else {
          c1[i] = v1
          c2[i] = v2
        }
      }
    }
  }
  (c1, c2)
}

///|
/// Apply Deb & Agrawal (1995) real-coded bounded Simulated Binary Crossover (SBX) to parents `p1` and `p2`.
/// Both offspring vectors are strictly clamped to `[bounds.lower[i], bounds.upper[i]]`.
pub fn sbx_crossover(
  p1 : Array[Double],
  p2 : Array[Double],
  bounds : Bounds,
  crossover_prob : Double,
  eta_c : Double,
  rng : DeterministicRng,
) -> (Array[Double], Array[Double]) raise ParetoError {
  validate_bounds(bounds)
  let dim = bounds.dim()
  if p1.length() != dim {
    raise DimensionMismatch(expected=dim, actual=p1.length())
  }
  if p2.length() != dim {
    raise DimensionMismatch(expected=dim, actual=p2.length())
  }
  validate_point(p1)
  validate_point(p2)
  if crossover_prob.is_nan() ||
    crossover_prob.is_inf() ||
    crossover_prob < 0.0 ||
    crossover_prob > 1.0 {
    raise InvalidParameter("crossover_prob must be finite and in [0.0, 1.0]")
  }
  if eta_c.is_nan() || eta_c.is_inf() || eta_c < 0.0 {
    raise InvalidParameter("eta_c must be finite and non-negative")
  }
  sbx_crossover_raw(p1, p2, bounds, crossover_prob, eta_c, rng)
}

///|
/// Internal non-raising bounded Polynomial Mutation (Deb & Goyal, 1996)
/// assuming pre-validated inputs and bounds.
fn polynomial_mutation_raw(
  x : Array[Double],
  bounds : Bounds,
  mutation_prob : Double,
  eta_m : Double,
  rng : DeterministicRng,
) -> Array[Double] {
  let dim = bounds.dim()
  let out = Array::make(dim, 0.0)
  let mut_pow = 1.0 / (eta_m + 1.0)
  for i in 0..<dim {
    let xl = bounds.lower[i]
    let xu = bounds.upper[i]
    let y = clamp_to_bounds(x[i], xl, xu)
    let span = xu - xl
    if span > 0.0 && !span.is_inf() && rng.next_unit() < mutation_prob {
      let delta1 = clamp_to_bounds((y - xl) / span, 0.0, 1.0)
      let delta2 = clamp_to_bounds((xu - y) / span, 0.0, 1.0)
      let u = rng.next_unit()
      let delta_q = if u < 0.5 {
        let xy = 1.0 - delta1
        let val = clamp_to_bounds(
          2.0 * u + (1.0 - 2.0 * u) * @math.pow(xy, eta_m + 1.0),
          0.0,
          1.0,
        )
        @math.pow(val, mut_pow) - 1.0
      } else {
        let xy = 1.0 - delta2
        let val = clamp_to_bounds(
          2.0 * (1.0 - u) + 2.0 * (u - 0.5) * @math.pow(xy, eta_m + 1.0),
          0.0,
          1.0,
        )
        1.0 - @math.pow(val, mut_pow)
      }
      out[i] = clamp_to_bounds(y + delta_q * span, xl, xu)
    } else {
      out[i] = y
    }
  }
  out
}

///|
/// Apply Deb & Goyal (1996) real-coded bounded Polynomial Mutation (PM) to decision vector `x`.
/// Every mutated coordinate is strictly clamped to `[bounds.lower[i], bounds.upper[i]]`.
pub fn polynomial_mutation(
  x : Array[Double],
  bounds : Bounds,
  mutation_prob : Double,
  eta_m : Double,
  rng : DeterministicRng,
) -> Array[Double] raise ParetoError {
  validate_bounds(bounds)
  let dim = bounds.dim()
  if x.length() != dim {
    raise DimensionMismatch(expected=dim, actual=x.length())
  }
  validate_point(x)
  if mutation_prob.is_nan() ||
    mutation_prob.is_inf() ||
    mutation_prob < 0.0 ||
    mutation_prob > 1.0 {
    raise InvalidParameter("mutation_prob must be finite and in [0.0, 1.0]")
  }
  if eta_m.is_nan() || eta_m.is_inf() || eta_m < 0.0 {
    raise InvalidParameter("eta_m must be finite and non-negative")
  }
  polynomial_mutation_raw(x, bounds, mutation_prob, eta_m, rng)
}
