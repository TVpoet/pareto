///|
fn normalize_pair(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  directions : Array[Direction]?,
) -> (Array[Array[Double]], Array[Array[Double]]) raise ParetoError {
  let na = normalize_matrix(approx, directions?)
  let nr = normalize_matrix(reference, directions?)
  if na[0].length() != nr[0].length() {
    raise DimensionMismatch(expected=nr[0].length(), actual=na[0].length())
  }
  (na, nr)
}

///|
fn euclidean_dist(a : Array[Double], b : Array[Double]) -> Double {
  let mut sum = 0.0
  for j in 0..<a.length() {
    let d = a[j] - b[j]
    sum = sum + d * d
  }
  sum.sqrt()
}

///|
/// Ishibuchi (2015) Pareto-compliant modified distance `sqrt(sum_j max(a_j - r_j, 0)^2)`
/// in canonical minimization coordinates.
fn modified_plus_dist(a : Array[Double], r : Array[Double]) -> Double {
  let mut sum = 0.0
  for j in 0..<a.length() {
    let diff = a[j] - r[j]
    if diff > 0.0 {
      sum = sum + diff * diff
    }
  }
  sum.sqrt()
}

///|
/// Generational Distance (`GD`): average Euclidean distance from each point in `approx`
/// to its nearest neighbor in `reference` (or quadratic RMS mean when `rms=true`).
pub fn gd(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  rms~ : Bool = false,
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (na, nr) = normalize_pair(approx, reference, directions)
  let mut acc = 0.0
  for i in 0..<na.length() {
    let mut best = 1.0 / 0.0
    for k in 0..<nr.length() {
      let d = euclidean_dist(na[i], nr[k])
      if d < best {
        best = d
      }
    }
    acc = acc + (if rms { best * best } else { best })
  }
  let mean = acc / na.length().to_double()
  if rms {
    mean.sqrt()
  } else {
    mean
  }
}

///|
/// Modified Generational Distance (`GD+`, Ishibuchi et al. 2015) using directional
/// dominance distance `max(a'_j - r'_j, 0)`.
pub fn gd_plus(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  rms~ : Bool = false,
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (na, nr) = normalize_pair(approx, reference, directions)
  let mut acc = 0.0
  for i in 0..<na.length() {
    let mut best = 1.0 / 0.0
    for k in 0..<nr.length() {
      let d = modified_plus_dist(na[i], nr[k])
      if d < best {
        best = d
      }
    }
    acc = acc + (if rms { best * best } else { best })
  }
  let mean = acc / na.length().to_double()
  if rms {
    mean.sqrt()
  } else {
    mean
  }
}

///|
/// Inverted Generational Distance (`IGD`): average Euclidean distance from each point
/// in `reference` to its nearest point in `approx` (jointly measuring convergence and coverage).
pub fn igd(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  rms~ : Bool = false,
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (na, nr) = normalize_pair(approx, reference, directions)
  let mut acc = 0.0
  for k in 0..<nr.length() {
    let mut best = 1.0 / 0.0
    for i in 0..<na.length() {
      let d = euclidean_dist(na[i], nr[k])
      if d < best {
        best = d
      }
    }
    acc = acc + (if rms { best * best } else { best })
  }
  let mean = acc / nr.length().to_double()
  if rms {
    mean.sqrt()
  } else {
    mean
  }
}

///|
/// Weakly Pareto-compliant Inverted Generational Distance (`IGD+`, Ishibuchi et al. 2015).
/// Guarantees `IGD+(A, R) <= IGD+(B, R)` whenever `A` weakly Pareto-dominates `B`.
pub fn igd_plus(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  rms~ : Bool = false,
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (na, nr) = normalize_pair(approx, reference, directions)
  let mut acc = 0.0
  for k in 0..<nr.length() {
    let mut best = 1.0 / 0.0
    for i in 0..<na.length() {
      let d = modified_plus_dist(na[i], nr[k])
      if d < best {
        best = d
      }
    }
    acc = acc + (if rms { best * best } else { best })
  }
  let mean = acc / nr.length().to_double()
  if rms {
    mean.sqrt()
  } else {
    mean
  }
}

///|
/// Zitzler additive epsilon indicator `I_{eps+}(approx, reference)`:
/// minimum additive translation `eps` such that `approx` weakly `eps`-dominates every point in `reference`.
pub fn epsilon_additive(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (na, nr) = normalize_pair(approx, reference, directions)
  let dim = na[0].length()
  let mut max_over_ref = -1.0 / 0.0
  for k in 0..<nr.length() {
    let r = nr[k]
    let mut min_over_approx = 1.0 / 0.0
    for i in 0..<na.length() {
      let a = na[i]
      let mut max_obj = -1.0 / 0.0
      for j in 0..<dim {
        let diff = a[j] - r[j]
        if diff > max_obj {
          max_obj = diff
        }
      }
      if max_obj < min_over_approx {
        min_over_approx = max_obj
      }
    }
    if min_over_approx > max_over_ref {
      max_over_ref = min_over_approx
    }
  }
  max_over_ref
}

///|
/// Zitzler multiplicative epsilon indicator `I_{eps*}(approx, reference)` for strictly positive objectives.
/// Uses `a_j / r_j` for `Minimize` objectives and `r_j / a_j` for `Maximize` objectives.
pub fn epsilon_multiplicative(
  approx : Array[Array[Double]],
  reference : Array[Array[Double]],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let _ = normalize_pair(approx, reference, directions)
  let dim = approx[0].length()
  let dirs = resolve_directions(dim, directions)
  for i in 0..<approx.length() {
    for j in 0..<dim {
      if approx[i][j] <= 0.0 {
        raise InvalidParameter(
          "multiplicative epsilon indicator requires strictly positive objectives",
        )
      }
    }
  }
  for k in 0..<reference.length() {
    for j in 0..<dim {
      if reference[k][j] <= 0.0 {
        raise InvalidParameter(
          "multiplicative epsilon indicator requires strictly positive reference objectives",
        )
      }
    }
  }
  let mut max_over_ref = -1.0 / 0.0
  for k in 0..<reference.length() {
    let r = reference[k]
    let mut min_over_approx = 1.0 / 0.0
    for i in 0..<approx.length() {
      let a = approx[i]
      let mut max_ratio = -1.0 / 0.0
      for j in 0..<dim {
        let ratio = match dirs[j] {
          Minimize => a[j] / r[j]
          Maximize => r[j] / a[j]
        }
        if ratio > max_ratio {
          max_ratio = ratio
        }
      }
      if max_ratio < min_over_approx {
        min_over_approx = max_ratio
      }
    }
    if min_over_approx > max_over_ref {
      max_over_ref = min_over_approx
    }
  }
  max_over_ref
}

///|
/// Schott's Spacing (`SP`) uniformity indicator based on L1 nearest-neighbor distances within `approx`.
/// Returns `0.0` for fronts of fewer than 2 points or perfectly equidistant fronts.
/// Optionally accepts `directions` to validate objective dimensionality against mixed-direction models.
pub fn spacing(
  approx : Array[Array[Double]],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let norm = normalize_matrix(approx, directions?)
  let n = norm.length()
  if n <= 1 {
    return 0.0
  }
  let dim = norm[0].length()
  let nn_dists = Array::make(n, 0.0)
  let mut sum_d = 0.0
  for i in 0..<n {
    let mut best = 1.0 / 0.0
    for j in 0..<n {
      if i != j {
        let mut l1 = 0.0
        for m in 0..<dim {
          l1 = l1 + (norm[i][m] - norm[j][m]).abs()
        }
        if l1 < best {
          best = l1
        }
      }
    }
    nn_dists[i] = best
    sum_d = sum_d + best
  }
  let mean_d = sum_d / n.to_double()
  let mut var_acc = 0.0
  for i in 0..<n {
    let diff = mean_d - nn_dists[i]
    var_acc = var_acc + diff * diff
  }
  (var_acc / (n - 1).to_double()).sqrt()
}

///|
/// Zitzler's Maximum Spread (`M3*`): Euclidean diagonal length of the bounding box spanned by `approx`.
/// Optionally accepts `directions` to validate objective dimensionality against mixed-direction models.
pub fn maximum_spread(
  approx : Array[Array[Double]],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let norm = normalize_matrix(approx, directions?)
  let n = norm.length()
  if n <= 1 {
    return 0.0
  }
  let dim = norm[0].length()
  let mut sum_sq = 0.0
  for m in 0..<dim {
    let mut lo = norm[0][m]
    let mut hi = norm[0][m]
    for i in 1..<n {
      let v = norm[i][m]
      if v < lo {
        lo = v
      }
      if v > hi {
        hi = v
      }
    }
    let span = hi - lo
    sum_sq = sum_sq + span * span
  }
  sum_sq.sqrt()
}
