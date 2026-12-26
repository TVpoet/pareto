///|
let pi_const : Double = 3.14159265358979323846

///|
fn validate_unit_decision(
  x : Array[Double],
  min_len : Int32,
) -> Unit raise ParetoError {
  validate_point(x)
  if x.length() < min_len {
    raise InvalidParameter(
      "decision vector length \{x.length()} must be >= \{min_len}",
    )
  }
  for i in 0..<x.length() {
    if x[i] < 0.0 || x[i] > 1.0 {
      raise InvalidParameter("benchmark decision variables must lie in [0, 1]")
    }
  }
}

///|
/// Evaluate the bi-objective convex benchmark `ZDT1(x)` for `x in [0, 1]^D` (`D >= 2`).
pub fn zdt1_evaluate(x : Array[Double]) -> Array[Double] raise ParetoError {
  validate_unit_decision(x, 2)
  let f1 = x[0]
  let mut sum = 0.0
  for i in 1..<x.length() {
    sum = sum + x[i]
  }
  let g = 1.0 + 9.0 * sum / (x.length() - 1).to_double()
  let f2 = g * (1.0 - (f1 / g).sqrt())
  [f1, f2]
}

///|
/// Sample `n_points` (`>= 2`) uniformly spaced points along the exact analytical `ZDT1` Pareto front `f2 = 1 - sqrt(f1)`.
pub fn zdt1_front(n_points : Int32) -> Array[Array[Double]] raise ParetoError {
  if n_points < 2 {
    raise InvalidParameter("n_points must be >= 2")
  }
  let denom = (n_points - 1).to_double()
  Array::makei(n_points, fn(i) {
    let f1 = i.to_double() / denom
    [f1, 1.0 - f1.sqrt()]
  })
}

///|
/// Evaluate the bi-objective non-convex benchmark `ZDT2(x)` for `x in [0, 1]^D` (`D >= 2`).
pub fn zdt2_evaluate(x : Array[Double]) -> Array[Double] raise ParetoError {
  validate_unit_decision(x, 2)
  let f1 = x[0]
  let mut sum = 0.0
  for i in 1..<x.length() {
    sum = sum + x[i]
  }
  let g = 1.0 + 9.0 * sum / (x.length() - 1).to_double()
  let ratio = f1 / g
  let f2 = g * (1.0 - ratio * ratio)
  [f1, f2]
}

///|
/// Sample `n_points` (`>= 2`) uniformly spaced points along the exact analytical `ZDT2` Pareto front `f2 = 1 - f1^2`.
pub fn zdt2_front(n_points : Int32) -> Array[Array[Double]] raise ParetoError {
  if n_points < 2 {
    raise InvalidParameter("n_points must be >= 2")
  }
  let denom = (n_points - 1).to_double()
  Array::makei(n_points, fn(i) {
    let f1 = i.to_double() / denom
    [f1, 1.0 - f1 * f1]
  })
}

///|
/// Evaluate the disconnected 5-region bi-objective benchmark `ZDT3(x)` for `x in [0, 1]^D` (`D >= 2`).
pub fn zdt3_evaluate(x : Array[Double]) -> Array[Double] raise ParetoError {
  validate_unit_decision(x, 2)
  let f1 = x[0]
  let mut sum = 0.0
  for i in 1..<x.length() {
    sum = sum + x[i]
  }
  let g = 1.0 + 9.0 * sum / (x.length() - 1).to_double()
  let ratio = f1 / g
  let f2 = g * (1.0 - ratio.sqrt() - ratio * @math.sin(10.0 * pi_const * f1))
  [f1, f2]
}

///|
/// Generate the disconnected `ZDT3` true Pareto front by filtering `n_samples` (`>= 10`) boundary evaluations.
pub fn zdt3_front(n_samples : Int32) -> Array[Array[Double]] raise ParetoError {
  if n_samples < 10 {
    raise InvalidParameter("n_samples for ZDT3 front must be >= 10")
  }
  let denom = (n_samples - 1).to_double()
  let candidates = Array::makei(n_samples, fn(i) {
    let f1 = i.to_double() / denom
    let f2 = 1.0 - f1.sqrt() - f1 * @math.sin(10.0 * pi_const * f1)
    [f1, f2]
  })
  pareto_front(candidates)
}

///|
/// Evaluate the scalable `M`-objective linear-simplex benchmark `DTLZ1(x, n_objectives)`.
pub fn dtlz1_evaluate(
  x : Array[Double],
  n_objectives : Int32,
) -> Array[Double] raise ParetoError {
  if n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  validate_unit_decision(x, n_objectives)
  let k = x.length() - n_objectives + 1
  let mut g_sum = 0.0
  for i in (n_objectives - 1)..<x.length() {
    let d = x[i] - 0.5
    g_sum = g_sum + d * d - @math.cos(20.0 * pi_const * d)
  }
  let g = 100.0 * (k.to_double() + g_sum)
  let f = Array::make(n_objectives, 0.0)
  for m in 0..<n_objectives {
    let mut val = 0.5 * (1.0 + g)
    let limit = n_objectives - 1 - m
    for j in 0..<limit {
      val = val * x[j]
    }
    if m > 0 {
      val = val * (1.0 - x[limit])
    }
    f[m] = val
  }
  f
}

///|
/// Sample the exact `DTLZ1` linear hyperplane Pareto front `sum_m f_m = 0.5` using Das-Dennis simplex divisions.
pub fn dtlz1_front(
  n_objectives : Int32,
  divisions : Int32,
) -> Array[Array[Double]] raise ParetoError {
  if n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  let weights = simplex_lattice_weights(n_objectives, divisions)
  weights.map(fn(w) { w.map(fn(v) { 0.5 * v }) })
}

///|
/// Evaluate the scalable `M`-objective spherical benchmark `DTLZ2(x, n_objectives)`.
pub fn dtlz2_evaluate(
  x : Array[Double],
  n_objectives : Int32,
) -> Array[Double] raise ParetoError {
  if n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  validate_unit_decision(x, n_objectives)
  let mut g = 0.0
  for i in (n_objectives - 1)..<x.length() {
    let d = x[i] - 0.5
    g = g + d * d
  }
  let half_pi = 0.5 * pi_const
  let f = Array::make(n_objectives, 0.0)
  for m in 0..<n_objectives {
    let mut val = 1.0 + g
    let limit = n_objectives - 1 - m
    for j in 0..<limit {
      val = val * @math.cos(x[j] * half_pi)
    }
    if m > 0 {
      val = val * @math.sin(x[limit] * half_pi)
    }
    f[m] = val
  }
  f
}

///|
/// Sample the exact `DTLZ2` unit-hypersphere Pareto front `sum_m f_m^2 = 1` (`f_m >= 0`)
/// by radial projection of Das-Dennis simplex lattice vectors.
pub fn dtlz2_front(
  n_objectives : Int32,
  divisions : Int32,
) -> Array[Array[Double]] raise ParetoError {
  if n_objectives < 2 {
    raise InvalidParameter("n_objectives must be >= 2")
  }
  let weights = simplex_lattice_weights(n_objectives, divisions)
  weights.map(fn(w) {
    let mut norm_sq = 0.0
    for j in 0..<w.length() {
      norm_sq = norm_sq + w[j] * w[j]
    }
    let norm = norm_sq.sqrt()
    w.map(fn(v) { v / norm })
  })
}
