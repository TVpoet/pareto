///|
/// Stateful online non-dominated archive maintaining incrementally updated Pareto-optimal candidates.
pub struct ParetoArchive[T] {
  directions : Array[Direction]
  duplicate_tol : Double
  mut items : Array[Candidate[T]]
  mut norm_items : Array[Array[Double]]
  mut evaluated_count : Int32
}

///|
/// Construct an empty online Pareto archive for `dim` objectives.
pub fn[T] ParetoArchive::new(
  dim : Int32,
  directions? : Array[Direction],
  duplicate_tol~ : Double = 0.0,
) -> ParetoArchive[T] raise ParetoError {
  if dim <= 0 {
    raise InvalidParameter("archive dimension must be positive")
  }
  if duplicate_tol.is_nan() || duplicate_tol.is_inf() || duplicate_tol < 0.0 {
    raise InvalidParameter("duplicate_tol must be finite and non-negative")
  }
  let dirs = resolve_directions(dim, directions)
  {
    directions: dirs.copy(),
    duplicate_tol,
    items: [],
    norm_items: [],
    evaluated_count: 0,
  }
}

///|
/// Number of objectives tracked by this archive.
pub fn[T] ParetoArchive::dimensions(self : ParetoArchive[T]) -> Int32 {
  self.directions.length()
}

///|
/// Copy of the per-objective optimization directions.
pub fn[T] ParetoArchive::directions(
  self : ParetoArchive[T],
) -> Array[Direction] {
  self.directions.copy()
}

///|
/// Current number of non-dominated solutions stored in the archive.
pub fn[T] ParetoArchive::len(self : ParetoArchive[T]) -> Int32 {
  self.items.length()
}

///|
/// Return `true` when the archive holds zero candidates.
pub fn[T] ParetoArchive::is_empty(self : ParetoArchive[T]) -> Bool {
  self.items.is_empty()
}

///|
/// Total number of candidate insertions evaluated since creation or last `clear`.
pub fn[T] ParetoArchive::total_evaluated(self : ParetoArchive[T]) -> Int32 {
  self.evaluated_count
}

///|
/// Reset the archive to empty state.
pub fn[T] ParetoArchive::clear(self : ParetoArchive[T]) -> Unit {
  self.items = []
  self.norm_items = []
  self.evaluated_count = 0
}

///|
fn chebyshev_gap(a : Array[Double], b : Array[Double]) -> Double {
  let mut max_d = 0.0
  for i in 0..<a.length() {
    let d = (a[i] - b[i]).abs()
    if d > max_d {
      max_d = d
    }
  }
  max_d
}

///|
/// Attempt to insert `(objectives, payload)` into the archive.
/// Returns `true` if accepted into the non-dominated front (evicting any dominated members),
/// or `false` if dominated or suppressed as a duplicate.
pub fn[T] ParetoArchive::insert(
  self : ParetoArchive[T],
  objectives : Array[Double],
  payload : T,
) -> Bool raise ParetoError {
  validate_point(objectives)
  let dim = self.directions.length()
  if objectives.length() != dim {
    raise DimensionMismatch(expected=dim, actual=objectives.length())
  }
  self.evaluated_count = self.evaluated_count + 1
  let norm = normalize_point(objectives, directions=self.directions)
  for i in 0..<self.norm_items.length() {
    let existing = self.norm_items[i]
    let rel = compare_min_raw(existing, norm)
    if rel == Dominates || rel == Equal {
      return false
    }
    if self.duplicate_tol > 0.0 &&
      rel != DominatedBy &&
      chebyshev_gap(existing, norm) <= self.duplicate_tol {
      return false
    }
  }
  let next_items : Array[Candidate[T]] = []
  let next_norms : Array[Array[Double]] = []
  for i in 0..<self.norm_items.length() {
    let rel = compare_min_raw(norm, self.norm_items[i])
    if rel != Dominates {
      next_items.push(self.items[i])
      next_norms.push(self.norm_items[i])
    }
  }
  next_items.push({ objectives: objectives.copy(), payload, })
  next_norms.push(norm)
  self.items = next_items
  self.norm_items = next_norms
  true
}

///|
/// Insert a batch of candidates sequentially and return how many were accepted at insertion time.
pub fn[T] ParetoArchive::insert_batch(
  self : ParetoArchive[T],
  candidates : Array[Candidate[T]],
) -> Int32 raise ParetoError {
  let mut accepted = 0
  for i in 0..<candidates.length() {
    if self.insert(candidates[i].objectives, candidates[i].payload) {
      accepted = accepted + 1
    }
  }
  accepted
}

///|
/// Defensive copy of all archived non-dominated candidates.
pub fn[T] ParetoArchive::entries(
  self : ParetoArchive[T],
) -> Array[Candidate[T]] {
  let out : Array[Candidate[T]] = []
  for i in 0..<self.items.length() {
    let c = self.items[i]
    out.push({ objectives: c.objectives.copy(), payload: c.payload, })
  }
  out
}

///|
/// Matrix of archived objective vectors in original objective coordinates.
pub fn[T] ParetoArchive::objectives_matrix(
  self : ParetoArchive[T],
) -> Array[Array[Double]] {
  let out : Array[Array[Double]] = []
  for i in 0..<self.items.length() {
    out.push(self.items[i].objectives.copy())
  }
  out
}

///|
/// Component-wise best objective vector across the current archive (in original coordinates).
pub fn[T] ParetoArchive::ideal_point(
  self : ParetoArchive[T],
) -> Array[Double] raise ParetoError {
  if self.items.is_empty() {
    raise EmptyFront
  }
  let dim = self.directions.length()
  let ideal = self.items[0].objectives.copy()
  for i in 1..<self.items.length() {
    let obj = self.items[i].objectives
    for j in 0..<dim {
      match self.directions[j] {
        Minimize => if obj[j] < ideal[j] { ideal[j] = obj[j] }
        Maximize => if obj[j] > ideal[j] { ideal[j] = obj[j] }
      }
    }
  }
  ideal
}

///|
/// Component-wise worst objective vector across the current archive (in original coordinates).
pub fn[T] ParetoArchive::nadir_point(
  self : ParetoArchive[T],
) -> Array[Double] raise ParetoError {
  if self.items.is_empty() {
    raise EmptyFront
  }
  let dim = self.directions.length()
  let nadir = self.items[0].objectives.copy()
  for i in 1..<self.items.length() {
    let obj = self.items[i].objectives
    for j in 0..<dim {
      match self.directions[j] {
        Minimize => if obj[j] > nadir[j] { nadir[j] = obj[j] }
        Maximize => if obj[j] < nadir[j] { nadir[j] = obj[j] }
      }
    }
  }
  nadir
}
