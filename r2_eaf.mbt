///|
/// Compute the Brockhoff-Wagner-Trautmann `R2` utility indicator using stabilized weighted
/// Tchebycheff scalarization relative to `ideal_point` across `weights`.
/// Lower values correspond to better convergence and coverage across the weight simplex.
pub fn r2_indicator(
  approx : Array[Array[Double]],
  weights : Array[Array[Double]],
  ideal_point : Array[Double],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  if weights.is_empty() {
    raise InvalidParameter("weights array must not be empty")
  }
  validate_point(ideal_point)
  let dim = ideal_point.length()
  let dirs = resolve_directions(dim, directions)
  let na = normalize_matrix(approx, directions=dirs)
  if na[0].length() != dim {
    raise DimensionMismatch(expected=dim, actual=na[0].length())
  }
  let ni = normalize_point(ideal_point, directions=dirs)
  for w_idx in 0..<weights.length() {
    let w = weights[w_idx]
    validate_point(w)
    if w.length() != dim {
      raise DimensionMismatch(expected=dim, actual=w.length())
    }
    for j in 0..<dim {
      if w[j] < 0.0 {
        raise InvalidParameter("weight components must be non-negative")
      }
    }
  }
  let eps_w = 1.0e-6
  let mut sum_min_utility = 0.0
  for w_idx in 0..<weights.length() {
    let w = weights[w_idx]
    let mut best_for_w = 1.0 / 0.0
    for i in 0..<na.length() {
      let a = na[i]
      let mut max_term = 0.0
      for j in 0..<dim {
        let wj = if w[j] > eps_w { w[j] } else { eps_w }
        let gap = a[j] - ni[j]
        let pos_gap = if gap > 0.0 { gap } else { 0.0 }
        let term = wj * pos_gap
        if term > max_term {
          max_term = term
        }
      }
      if max_term < best_for_w {
        best_for_w = max_term
      }
    }
    sum_min_utility = sum_min_utility + best_for_w
  }
  sum_min_utility / weights.length().to_double()
}

///|
fn extract_2d_staircase_min(pts : Array[Array[Double]]) -> Array[Array[Double]] {
  let sorted = pts.copy()
  sorted.sort_by(fn(a, b) {
    if a[0] < b[0] {
      -1
    } else if a[0] > b[0] {
      1
    } else if a[1] < b[1] {
      -1
    } else if a[1] > b[1] {
      1
    } else {
      0
    }
  })
  let out : Array[Array[Double]] = []
  let mut min_y = 1.0 / 0.0
  for i in 0..<sorted.length() {
    if sorted[i][1] < min_y {
      out.push(sorted[i])
      min_y = sorted[i][1]
    }
  }
  out
}

///|
/// Evaluate the 2D Empirical Attainment Function (`EAF`) probability in `[0.0, 1.0]`
/// at each point in `query_points` across `runs` independent stochastic approximation sets
/// in `O(K log K + |Q| K)` time (`K` total points across runs, `|Q|` query points).
pub fn eaf_2d_evaluate(
  runs : Array[Array[Array[Double]]],
  query_points : Array[Array[Double]],
  directions? : Array[Direction],
) -> Array[Double] raise ParetoError {
  if runs.is_empty() {
    raise InvalidParameter("runs must contain at least one run")
  }
  let dirs = resolve_directions(2, directions)
  let n_runs = runs.length()
  let run_fronts : Array[Array[Array[Double]]] = []
  for r in 0..<n_runs {
    let nr = normalize_matrix(runs[r], directions=dirs)
    if nr[0].length() != 2 {
      raise DimensionMismatch(expected=2, actual=nr[0].length())
    }
    run_fronts.push(extract_2d_staircase_min(nr))
  }
  let nq = normalize_matrix(query_points, directions=dirs)
  if nq[0].length() != 2 {
    raise DimensionMismatch(expected=2, actual=nq[0].length())
  }
  let probs = Array::make(nq.length(), 0.0)
  for q_idx in 0..<nq.length() {
    let q = nq[q_idx]
    let mut attained = 0
    for r in 0..<n_runs {
      let front = run_fronts[r]
      let mut hit = false
      for i in 0..<front.length() {
        if front[i][0] <= q[0] && front[i][1] <= q[1] {
          hit = true
          break
        }
      }
      if hit {
        attained = attained + 1
      }
    }
    probs[q_idx] = attained.to_double() / n_runs.to_double()
  }
  probs
}

///|
/// Extract exact corner points of the 2D Empirical Attainment Surface attained by at least
/// `level_percent` (`(0, 100]`) of `runs` (e.g., `50.0` for median attainment, `100.0` for worst-case guaranteed attainment)
/// in `O(K log K + U R log R)` time (`K` total run points across `R` runs, `U <= K` unique staircase `x`-coordinates).
/// Returned points are expressed in original objective coordinates.
pub fn eaf_2d_quantile(
  runs : Array[Array[Array[Double]]],
  level_percent : Double,
  directions? : Array[Direction],
) -> Array[Array[Double]] raise ParetoError {
  if runs.is_empty() {
    raise InvalidParameter("runs must contain at least one run")
  }
  if level_percent.is_nan() ||
    level_percent.is_inf() ||
    level_percent <= 0.0 ||
    level_percent > 100.0 {
    raise InvalidParameter("level_percent must be in (0.0, 100.0]")
  }
  let dirs = resolve_directions(2, directions)
  let n_runs = runs.length()
  let raw_k = (level_percent / 100.0 * n_runs.to_double() - 1.0e-12)
    .ceil()
    .to_int()
  let k = if raw_k < 1 { 1 } else if raw_k > n_runs { n_runs } else { raw_k }
  let run_fronts : Array[Array[Array[Double]]] = []
  let all_xs : Array[Double] = []
  for r in 0..<n_runs {
    let nr = normalize_matrix(runs[r], directions=dirs)
    if nr[0].length() != 2 {
      raise DimensionMismatch(expected=2, actual=nr[0].length())
    }
    let st = extract_2d_staircase_min(nr)
    for i in 0..<st.length() {
      all_xs.push(st[i][0])
    }
    run_fronts.push(st)
  }
  all_xs.sort_by(fn(a, b) { if a < b { -1 } else if a > b { 1 } else { 0 } })
  let unique_xs : Array[Double] = []
  for i in 0..<all_xs.length() {
    if i == 0 || all_xs[i] > all_xs[i - 1] {
      unique_xs.push(all_xs[i])
    }
  }
  let ptrs = Array::make(n_runs, 0)
  let cur_y = Array::make(n_runs, 1.0 / 0.0)
  let mut prev_yk = 1.0 / 0.0
  let corners : Array[Array[Double]] = []
  for xi in 0..<unique_xs.length() {
    let xc = unique_xs[xi]
    for r in 0..<n_runs {
      let st = run_fronts[r]
      while ptrs[r] < st.length() && st[ptrs[r]][0] <= xc {
        cur_y[r] = st[ptrs[r]][1]
        ptrs[r] = ptrs[r] + 1
      }
    }
    let finite_ys : Array[Double] = []
    for r in 0..<n_runs {
      if !cur_y[r].is_inf() {
        finite_ys.push(cur_y[r])
      }
    }
    if finite_ys.length() >= k {
      finite_ys.sort_by(fn(a, b) {
        if a < b {
          -1
        } else if a > b {
          1
        } else {
          0
        }
      })
      let yk = finite_ys[k - 1]
      if yk < prev_yk {
        // Involution maps canonical minimization coordinates back to original sense
        corners.push(normalize_point([xc, yk], directions=dirs))
        prev_yk = yk
      }
    }
  }
  corners
}
