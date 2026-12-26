///|
/// Errors raised by Pareto front operations, indicator evaluations, and archives.
#derive(Eq, Debug)
pub(all) suberror ParetoError {
  DimensionMismatch(expected~ : Int32, actual~ : Int32)
  EmptyObjectives
  EmptyFront
  InvalidParameter(String)
}

///|
pub impl Show for ParetoError with fn output(self, logger) {
  match self {
    DimensionMismatch(expected~, actual~) =>
      logger.write_string(
        "DimensionMismatch(expected=\{expected}, actual=\{actual})",
      )
    EmptyObjectives => logger.write_string("EmptyObjectives")
    EmptyFront => logger.write_string("EmptyFront")
    InvalidParameter(msg) => logger.write_string("InvalidParameter(\{msg})")
  }
}

///|
/// Optimization sense for an individual objective component.
#derive(Eq, Debug)
pub(all) enum Direction {
  Minimize
  Maximize
}

///|
/// Pairwise Pareto order between two objective vectors.
#derive(Eq, Debug)
pub(all) enum DominanceRelation {
  Dominates
  DominatedBy
  NonDominated
  Equal
}

///|
/// Objective vector paired with an associated decision-space payload or design ID.
#derive(Eq, Debug)
pub(all) struct Candidate[T] {
  objectives : Array[Double]
  payload : T
}

///|
/// Validate that an objective vector is non-empty and contains only finite numbers.
pub fn validate_point(point : Array[Double]) -> Unit raise ParetoError {
  if point.is_empty() {
    raise EmptyObjectives
  }
  for i in 0..<point.length() {
    let v = point[i]
    if v.is_nan() || v.is_inf() {
      raise InvalidParameter("objective component at index \{i} must be finite")
    }
  }
}

///|
/// Construct a validated `Candidate` with a defensive copy of `objectives`.
pub fn[T] Candidate::new(
  objectives : Array[Double],
  payload : T,
) -> Candidate[T] raise ParetoError {
  validate_point(objectives)
  { objectives: objectives.copy(), payload, }
}

///|
/// Create a direction array of length `dim` with every objective set to `Minimize`.
pub fn all_minimize(dim : Int32) -> Array[Direction] raise ParetoError {
  if dim <= 0 {
    raise InvalidParameter("dimension must be positive")
  }
  Array::make(dim, Minimize)
}

///|
/// Create a direction array of length `dim` with every objective set to `Maximize`.
pub fn all_maximize(dim : Int32) -> Array[Direction] raise ParetoError {
  if dim <= 0 {
    raise InvalidParameter("dimension must be positive")
  }
  Array::make(dim, Maximize)
}

///|
/// Resolve an optional direction specification against `dim`, validating length.
fn resolve_directions(
  dim : Int32,
  directions : Array[Direction]?,
) -> Array[Direction] raise ParetoError {
  if dim <= 0 {
    raise EmptyObjectives
  }
  match directions {
    None => Array::make(dim, Minimize)
    Some(dirs) => {
      if dirs.length() != dim {
        raise DimensionMismatch(expected=dim, actual=dirs.length())
      }
      dirs
    }
  }
}

///|
/// Map an objective vector into canonical minimization coordinates (`Maximize` negated).
pub fn normalize_point(
  point : Array[Double],
  directions? : Array[Direction],
) -> Array[Double] raise ParetoError {
  validate_point(point)
  let dim = point.length()
  let dirs = resolve_directions(dim, directions)
  let out = Array::make(dim, 0.0)
  for i in 0..<dim {
    out[i] = match dirs[i] {
      Minimize => point[i]
      Maximize => -point[i]
    }
  }
  out
}

///|
/// Validate and map a non-empty matrix of objective vectors into canonical minimization space.
pub fn normalize_matrix(
  points : Array[Array[Double]],
  directions? : Array[Direction],
) -> Array[Array[Double]] raise ParetoError {
  if points.is_empty() {
    raise EmptyFront
  }
  validate_point(points[0])
  let dim = points[0].length()
  let dirs = resolve_directions(dim, directions)
  let out : Array[Array[Double]] = []
  for idx in 0..<points.length() {
    let p = points[idx]
    if p.length() != dim {
      raise DimensionMismatch(expected=dim, actual=p.length())
    }
    validate_point(p)
    let row = Array::make(dim, 0.0)
    for j in 0..<dim {
      row[j] = match dirs[j] {
        Minimize => p[j]
        Maximize => -p[j]
      }
    }
    out.push(row)
  }
  out
}
