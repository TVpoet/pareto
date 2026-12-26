///|
/// Compare two already-normalized minimization vectors without re-allocating.
fn compare_min_raw(a : Array[Double], b : Array[Double]) -> DominanceRelation {
  let dim = a.length()
  let mut a_better = false
  let mut b_better = false
  for i in 0..<dim {
    if a[i] < b[i] {
      a_better = true
    } else if a[i] > b[i] {
      b_better = true
    }
    if a_better && b_better {
      return NonDominated
    }
  }
  if a_better {
    Dominates
  } else if b_better {
    DominatedBy
  } else {
    Equal
  }
}

///|
/// Determine the pairwise Pareto relation between objective vectors `a` and `b`.
pub fn compare_dominance(
  a : Array[Double],
  b : Array[Double],
  directions? : Array[Direction],
) -> DominanceRelation raise ParetoError {
  validate_point(a)
  validate_point(b)
  if a.length() != b.length() {
    raise DimensionMismatch(expected=a.length(), actual=b.length())
  }
  let na = normalize_point(a, directions?)
  let nb = normalize_point(b, directions?)
  compare_min_raw(na, nb)
}

///|
/// Return `true` iff `a` strictly Pareto-dominates `b` (no worse in all objectives, strictly better in at least one).
pub fn dominates(
  a : Array[Double],
  b : Array[Double],
  directions? : Array[Direction],
) -> Bool raise ParetoError {
  compare_dominance(a, b, directions?) == Dominates
}

///|
/// Return `true` iff `a` weakly Pareto-dominates `b` (`a` is at least as good as `b` in every objective).
pub fn weakly_dominates(
  a : Array[Double],
  b : Array[Double],
  directions? : Array[Direction],
) -> Bool raise ParetoError {
  let rel = compare_dominance(a, b, directions?)
  rel == Dominates || rel == Equal
}

///|
/// Return `true` iff `a` additively epsilon-dominates `b`, i.e. `a'_i - eps_i <= b'_i` for all `i`
/// in canonical minimization coordinates, with `eps_i >= 0`.
pub fn epsilon_dominates(
  a : Array[Double],
  b : Array[Double],
  eps : Array[Double],
  directions? : Array[Direction],
) -> Bool raise ParetoError {
  validate_point(a)
  validate_point(b)
  if a.length() != b.length() {
    raise DimensionMismatch(expected=a.length(), actual=b.length())
  }
  if eps.length() != a.length() {
    raise DimensionMismatch(expected=a.length(), actual=eps.length())
  }
  for i in 0..<eps.length() {
    if eps[i].is_nan() || eps[i].is_inf() || eps[i] < 0.0 {
      raise InvalidParameter(
        "epsilon tolerances must be finite and non-negative",
      )
    }
  }
  let na = normalize_point(a, directions?)
  let nb = normalize_point(b, directions?)
  for i in 0..<na.length() {
    if na[i] - eps[i] > nb[i] {
      return false
    }
  }
  true
}

///|
/// Compute the Laumanns epsilon-box integer grid index `floor(a'_i / eps_i)` in canonical minimization space.
pub fn epsilon_box_index(
  point : Array[Double],
  eps : Array[Double],
  directions? : Array[Direction],
) -> Array[Int32] raise ParetoError {
  validate_point(point)
  if eps.length() != point.length() {
    raise DimensionMismatch(expected=point.length(), actual=eps.length())
  }
  let np = normalize_point(point, directions?)
  let idx = Array::make(np.length(), 0)
  for i in 0..<np.length() {
    let e = eps[i]
    if e.is_nan() || e.is_inf() || e <= 0.0 {
      raise InvalidParameter(
        "epsilon box width must be strictly positive and finite",
      )
    }
    let q = np[i] / e
    let nearest = q.round()
    let tol = 1.0e-12 * (1.0 + q.abs())
    if (nearest - q).abs() <= tol {
      idx[i] = nearest.to_int()
    } else {
      idx[i] = q.floor().to_int()
    }
  }
  idx
}

///|
/// Lexicographic comparison of two equal-length vectors (`-1` if `a < b`, `0` if `a == b`, `1` if `a > b`).
pub fn lexicographic_compare(
  a : Array[Double],
  b : Array[Double],
) -> Int32 raise ParetoError {
  validate_point(a)
  validate_point(b)
  if a.length() != b.length() {
    raise DimensionMismatch(expected=a.length(), actual=b.length())
  }
  for i in 0..<a.length() {
    if a[i] < b[i] {
      return -1
    } else if a[i] > b[i] {
      return 1
    }
  }
  0
}
