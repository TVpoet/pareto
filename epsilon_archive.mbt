///|
/// Bounded-granularity Laumanns epsilon-box dominance archive guaranteeing both
/// convergence and bounded archive cardinality.
pub struct EpsilonArchive[T] {
  directions : Array[Direction]
  eps : Array[Double]
  mut items : Array[Candidate[T]]
  mut norm_items : Array[Array[Double]]
  mut boxes : Array[Array[Int32]]
  mut evaluated_count : Int32
}

///|
/// Construct an epsilon-box archive with per-objective grid widths `eps[i] > 0`.
pub fn[T] EpsilonArchive::new(
  eps : Array[Double],
  directions? : Array[Direction],
) -> EpsilonArchive[T] raise ParetoError {
  if eps.is_empty() {
    raise EmptyObjectives
  }
  for i in 0..<eps.length() {
    if eps[i].is_nan() || eps[i].is_inf() || eps[i] <= 0.0 {
      raise InvalidParameter("all epsilon widths must be finite and > 0")
    }
  }
  let dirs = resolve_directions(eps.length(), directions)
  {
    directions: dirs.copy(),
    eps: eps.copy(),
    items: [],
    norm_items: [],
    boxes: [],
    evaluated_count: 0,
  }
}

///|
fn compare_int_box(a : Array[Int32], b : Array[Int32]) -> DominanceRelation {
  let mut a_better = false
  let mut b_better = false
  for i in 0..<a.length() {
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
fn box_corner_dist_sq(
  norm : Array[Double],
  box : Array[Int32],
  eps : Array[Double],
) -> Double {
  let mut acc = 0.0
  for i in 0..<norm.length() {
    let corner = box[i].to_double() * eps[i]
    let scaled = (norm[i] - corner) / eps[i]
    acc = acc + scaled * scaled
  }
  acc
}

///|
/// Insert `(objectives, payload)` under Laumanns epsilon-box dominance rules.
/// Within the same non-dominated epsilon box, retains the candidate dominating the occupant
/// or lying closer to the box's ideal corner.
pub fn[T] EpsilonArchive::insert(
  self : EpsilonArchive[T],
  objectives : Array[Double],
  payload : T,
) -> Bool raise ParetoError {
  validate_point(objectives)
  let dim = self.eps.length()
  if objectives.length() != dim {
    raise DimensionMismatch(expected=dim, actual=objectives.length())
  }
  self.evaluated_count = self.evaluated_count + 1
  let norm = normalize_point(objectives, directions=self.directions)
  let box = epsilon_box_index(objectives, self.eps, directions=self.directions)
  for i in 0..<self.boxes.length() {
    match compare_int_box(self.boxes[i], box) {
      Dominates => return false
      Equal => {
        let pt_rel = compare_min_raw(norm, self.norm_items[i])
        if pt_rel == Dominates {
          self.items[i] = { objectives: objectives.copy(), payload, }
          self.norm_items[i] = norm
          return true
        }
        if pt_rel == DominatedBy || pt_rel == Equal {
          return false
        }
        let d_new = box_corner_dist_sq(norm, box, self.eps)
        let d_old = box_corner_dist_sq(self.norm_items[i], box, self.eps)
        if d_new < d_old {
          self.items[i] = { objectives: objectives.copy(), payload, }
          self.norm_items[i] = norm
          return true
        }
        return false
      }
      DominatedBy | NonDominated => ()
    }
  }
  let next_items : Array[Candidate[T]] = []
  let next_norms : Array[Array[Double]] = []
  let next_boxes : Array[Array[Int32]] = []
  for i in 0..<self.boxes.length() {
    if compare_int_box(box, self.boxes[i]) != Dominates {
      next_items.push(self.items[i])
      next_norms.push(self.norm_items[i])
      next_boxes.push(self.boxes[i])
    }
  }
  next_items.push({ objectives: objectives.copy(), payload, })
  next_norms.push(norm)
  next_boxes.push(box)
  self.items = next_items
  self.norm_items = next_norms
  self.boxes = next_boxes
  true
}

///|
/// Current number of active epsilon boxes in the archive.
pub fn[T] EpsilonArchive::len(self : EpsilonArchive[T]) -> Int32 {
  self.items.length()
}

///|
/// Return `true` when the epsilon archive is empty.
pub fn[T] EpsilonArchive::is_empty(self : EpsilonArchive[T]) -> Bool {
  self.items.is_empty()
}

///|
/// Total insertions evaluated by this epsilon archive.
pub fn[T] EpsilonArchive::total_evaluated(self : EpsilonArchive[T]) -> Int32 {
  self.evaluated_count
}

///|
/// Defensive copy of archived candidates.
pub fn[T] EpsilonArchive::entries(
  self : EpsilonArchive[T],
) -> Array[Candidate[T]] {
  let out : Array[Candidate[T]] = []
  for i in 0..<self.items.length() {
    let c = self.items[i]
    out.push({ objectives: c.objectives.copy(), payload: c.payload, })
  }
  out
}

///|
/// Matrix of archived objective vectors in original coordinates.
pub fn[T] EpsilonArchive::objectives_matrix(
  self : EpsilonArchive[T],
) -> Array[Array[Double]] {
  let out : Array[Array[Double]] = []
  for i in 0..<self.items.length() {
    out.push(self.items[i].objectives.copy())
  }
  out
}

///|
/// Copy of integer epsilon-box coordinates corresponding to `entries()`.
pub fn[T] EpsilonArchive::boxes(
  self : EpsilonArchive[T],
) -> Array[Array[Int32]] {
  let out : Array[Array[Int32]] = []
  for i in 0..<self.boxes.length() {
    out.push(self.boxes[i].copy())
  }
  out
}
