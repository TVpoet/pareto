///|
fn resolve_normalized_weights(
  dim : Int32,
  weights : Array[Double]?,
) -> Array[Double] raise ParetoError {
  match weights {
    None => Array::make(dim, 1.0 / dim.to_double())
    Some(w) => {
      validate_point(w)
      if w.length() != dim {
        raise DimensionMismatch(expected=dim, actual=w.length())
      }
      let mut sum = 0.0
      for j in 0..<dim {
        if w[j] < 0.0 {
          raise InvalidParameter("MCDM weights must be non-negative")
        }
        sum = sum + w[j]
      }
      if sum <= 0.0 {
        raise InvalidParameter("MCDM weights must have strictly positive sum")
      }
      let out = Array::make(dim, 0.0)
      for j in 0..<dim {
        out[j] = w[j] / sum
      }
      out
    }
  }
}

///|
fn minmax_unit_matrix(norm : Array[Array[Double]]) -> Array[Array[Double]] {
  let n = norm.length()
  let dim = norm[0].length()
  let lo = norm[0].copy()
  let hi = norm[0].copy()
  for i in 1..<n {
    for j in 0..<dim {
      if norm[i][j] < lo[j] {
        lo[j] = norm[i][j]
      }
      if norm[i][j] > hi[j] {
        hi[j] = norm[i][j]
      }
    }
  }
  let unit : Array[Array[Double]] = []
  for i in 0..<n {
    let row = Array::make(dim, 0.0)
    for j in 0..<dim {
      let span = hi[j] - lo[j]
      row[j] = if span > 0.0 { (norm[i][j] - lo[j]) / span } else { 0.0 }
    }
    unit.push(row)
  }
  unit
}

///|
/// Select the index of the compromise solution minimizing weighted Euclidean distance
/// to the Utopia origin in min-max normalized objective space `[0, 1]^M`.
pub fn utopia_nadir_compromise(
  front : Array[Array[Double]],
  weights? : Array[Double],
  directions? : Array[Direction],
) -> Int32 raise ParetoError {
  let norm = normalize_matrix(front, directions?)
  let dim = norm[0].length()
  let w = resolve_normalized_weights(dim, weights)
  let unit = minmax_unit_matrix(norm)
  let mut best_idx = 0
  let mut best_dist_sq = 1.0 / 0.0
  for i in 0..<unit.length() {
    let mut d2 = 0.0
    for j in 0..<dim {
      let t = w[j] * unit[i][j]
      d2 = d2 + t * t
    }
    if d2 < best_dist_sq {
      best_dist_sq = d2
      best_idx = i
    }
  }
  best_idx
}

///|
/// Compute shift- and scale-invariant TOPSIS relative closeness scores in `[0.0, 1.0]`
/// for every candidate in `front` (higher score indicates closer proximity to the Positive Ideal Solution).
pub fn topsis_scores(
  front : Array[Array[Double]],
  weights? : Array[Double],
  directions? : Array[Direction],
) -> Array[Double] raise ParetoError {
  let norm = normalize_matrix(front, directions?)
  let n = norm.length()
  let dim = norm[0].length()
  let w = resolve_normalized_weights(dim, weights)
  let utopia = norm[0].copy()
  for i in 1..<n {
    for j in 0..<dim {
      if norm[i][j] < utopia[j] {
        utopia[j] = norm[i][j]
      }
    }
  }
  let col_norms = Array::make(dim, 0.0)
  for j in 0..<dim {
    let mut sum_sq = 0.0
    for i in 0..<n {
      let g = norm[i][j] - utopia[j]
      sum_sq = sum_sq + g * g
    }
    col_norms[j] = sum_sq.sqrt()
  }
  let weighted : Array[Array[Double]] = []
  let nis = Array::make(dim, 0.0)
  for i in 0..<n {
    let row = Array::make(dim, 0.0)
    for j in 0..<dim {
      let v = if col_norms[j] > 0.0 {
        w[j] * ((norm[i][j] - utopia[j]) / col_norms[j])
      } else {
        0.0
      }
      row[j] = v
      if v > nis[j] {
        nis[j] = v
      }
    }
    weighted.push(row)
  }
  let scores = Array::make(n, 0.0)
  for i in 0..<n {
    let mut d_pos_sq = 0.0
    let mut d_neg_sq = 0.0
    for j in 0..<dim {
      let v = weighted[i][j]
      d_pos_sq = d_pos_sq + v * v
      let diff_neg = nis[j] - v
      d_neg_sq = d_neg_sq + diff_neg * diff_neg
    }
    let d_pos = d_pos_sq.sqrt()
    let d_neg = d_neg_sq.sqrt()
    let denom = d_pos + d_neg
    scores[i] = if denom > 0.0 { d_neg / denom } else { 1.0 }
  }
  scores
}

///|
/// Rank all candidates in `front` by descending TOPSIS closeness score, returning `(index, score)` pairs.
pub fn topsis_rank(
  front : Array[Array[Double]],
  weights? : Array[Double],
  directions? : Array[Direction],
) -> Array[(Int32, Double)] raise ParetoError {
  let scores = topsis_scores(front, weights?, directions?)
  let ranked = Array::makei(scores.length(), fn(i) { (i, scores[i]) })
  ranked.sort_by(fn(a, b) {
    if a.1 > b.1 {
      -1
    } else if a.1 < b.1 {
      1
    } else if a.0 < b.0 {
      -1
    } else if a.0 > b.0 {
      1
    } else {
      0
    }
  })
  ranked
}

///|
/// Return the index of the highest-ranked TOPSIS compromise solution.
pub fn topsis_best(
  front : Array[Array[Double]],
  weights? : Array[Double],
  directions? : Array[Direction],
) -> Int32 raise ParetoError {
  topsis_rank(front, weights?, directions?)[0].0
}

///|
/// Select the candidate minimizing Wierzbicki's Augmented Achievement Scalarizing Function (`ASF`)
/// relative to a target `aspiration` vector (`max_j w_j (f'_j - z'_j) + rho * sum_j w_j (f'_j - z'_j)`).
pub fn asf_select(
  front : Array[Array[Double]],
  aspiration : Array[Double],
  weights? : Array[Double],
  rho~ : Double = 1.0e-6,
  directions? : Array[Direction],
) -> Int32 raise ParetoError {
  if rho.is_nan() || rho.is_inf() || rho < 0.0 {
    raise InvalidParameter("ASF augmentation coefficient rho must be >= 0")
  }
  validate_point(aspiration)
  let dim = aspiration.length()
  let dirs = resolve_directions(dim, directions)
  let norm = normalize_matrix(front, directions=dirs)
  if norm[0].length() != dim {
    raise DimensionMismatch(expected=dim, actual=norm[0].length())
  }
  let na = normalize_point(aspiration, directions=dirs)
  let w = resolve_normalized_weights(dim, weights)
  let mut best_idx = 0
  let mut best_asf = 1.0 / 0.0
  for i in 0..<norm.length() {
    let mut max_term = -1.0 / 0.0
    let mut sum_term = 0.0
    for j in 0..<dim {
      let term = w[j] * (norm[i][j] - na[j])
      if term > max_term {
        max_term = term
      }
      sum_term = sum_term + term
    }
    let val = max_term + rho * sum_term
    if val < best_asf {
      best_asf = val
      best_idx = i
    }
  }
  best_idx
}

///|
/// Solve `a * x = [1, ..., 1]` via Gaussian elimination with partial pivoting; returns `None` if singular.
fn solve_ones_hyperplane(mat_in : Array[Array[Double]]) -> Array[Double]? {
  let m = mat_in.length()
  let aug : Array[Array[Double]] = []
  for i in 0..<m {
    let row = Array::make(m + 1, 1.0)
    for j in 0..<m {
      row[j] = mat_in[i][j]
    }
    aug.push(row)
  }
  for col in 0..<m {
    let mut pivot = col
    let mut max_abs = aug[col][col].abs()
    for r in (col + 1)..<m {
      let v = aug[r][col].abs()
      if v > max_abs {
        max_abs = v
        pivot = r
      }
    }
    if max_abs < 1.0e-10 {
      return None
    }
    if pivot != col {
      let tmp = aug[col]
      aug[col] = aug[pivot]
      aug[pivot] = tmp
    }
    let diag = aug[col][col]
    for r in (col + 1)..<m {
      let factor = aug[r][col] / diag
      for c in col..<=m {
        aug[r][c] = aug[r][c] - factor * aug[col][c]
      }
    }
  }
  let sol = Array::make(m, 0.0)
  let mut r = m - 1
  while r >= 0 {
    let mut rhs = aug[r][m]
    for c in (r + 1)..<m {
      rhs = rhs - aug[r][c] * sol[c]
    }
    sol[r] = rhs / aug[r][r]
    r = r - 1
  }
  Some(sol)
}

///|
/// Compute perpendicular convex-bulge knee scores across `front` relative to the extreme-anchor hyperplane
/// (Das 1999; Branke et al. 2004). Larger positive scores indicate stronger knee trade-off curvature toward Utopia.
pub fn knee_scores(
  front : Array[Array[Double]],
  directions? : Array[Direction],
) -> Array[Double] raise ParetoError {
  let norm = normalize_matrix(front, directions?)
  let n = norm.length()
  let dim = norm[0].length()
  if n <= 2 || dim == 1 {
    return Array::make(n, 0.0)
  }
  let unit = minmax_unit_matrix(norm)
  let anchors : Array[Array[Double]] = []
  for m in 0..<dim {
    let mut best_i = 0
    let mut best_v = 1.0 / 0.0
    for i in 0..<n {
      let mut sum_other = 0.0
      for j in 0..<dim {
        if j != m {
          sum_other = sum_other + unit[i][j]
        }
      }
      let score = unit[i][m] + 1.0e-6 * sum_other
      if score < best_v {
        best_v = score
        best_i = i
      }
    }
    anchors.push(unit[best_i])
  }
  let normal = match solve_ones_hyperplane(anchors) {
    Some(sol) => {
      let mut all_pos = true
      for j in 0..<dim {
        if sol[j] <= 1.0e-9 {
          all_pos = false
          break
        }
      }
      if all_pos {
        sol
      } else {
        Array::make(dim, 1.0)
      }
    }
    None => Array::make(dim, 1.0)
  }
  let mut norm_sq = 0.0
  for j in 0..<dim {
    norm_sq = norm_sq + normal[j] * normal[j]
  }
  let norm_len = norm_sq.sqrt()
  let scores = Array::make(n, 0.0)
  for i in 0..<n {
    let mut dot = 0.0
    for j in 0..<dim {
      dot = dot + normal[j] * unit[i][j]
    }
    scores[i] = (1.0 - dot) / norm_len
  }
  scores
}

///|
/// Identify the index of the maximum-bulge knee point on `front`.
pub fn knee_point_index(
  front : Array[Array[Double]],
  directions? : Array[Direction],
) -> Int32 raise ParetoError {
  let scores = knee_scores(front, directions?)
  let mut best_i = 0
  let mut best_s = scores[0]
  for i in 1..<scores.length() {
    if scores[i] > best_s {
      best_s = scores[i]
      best_i = i
    }
  }
  best_i
}
