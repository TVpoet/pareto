///|
/// Iteratively prune `candidates` down to `max_size` using greedy minimum exclusive-hypervolume eviction
/// (SMS-EMOA environmental selection), breaking zero-contribution ties by non-dominated rank and crowding distance.
pub fn[T] prune_by_hypervolume(
  candidates : Array[Candidate[T]],
  max_size : Int32,
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Array[Candidate[T]] raise ParetoError {
  if max_size <= 0 {
    raise InvalidParameter("max_size must be positive")
  }
  validate_point(ref_point)
  let pool : Array[Candidate[T]] = []
  for i in 0..<candidates.length() {
    let c = candidates[i]
    validate_point(c.objectives)
    if c.objectives.length() != ref_point.length() {
      raise DimensionMismatch(
        expected=ref_point.length(),
        actual=c.objectives.length(),
      )
    }
    pool.push({ objectives: c.objectives.copy(), payload: c.payload, })
  }
  while pool.length() > max_size {
    let pts = pool.map(fn(c) { c.objectives })
    let contribs = hypervolume_contributions(pts, ref_point, directions?)
    let mut min_c = contribs[0]
    for i in 1..<contribs.length() {
      if contribs[i] < min_c {
        min_c = contribs[i]
      }
    }
    let tied : Array[Int32] = []
    for i in 0..<contribs.length() {
      if contribs[i] - min_c <= 1.0e-15 {
        tied.push(i)
      }
    }
    let evict_idx = if tied.length() == 1 {
      tied[0]
    } else {
      let nds = non_dominated_sort(pts, directions?)
      let cd = crowding_distance(pts)
      let mut worst = tied[0]
      for k in 1..<tied.length() {
        let idx = tied[k]
        if nds.ranks[idx] > nds.ranks[worst] ||
          (nds.ranks[idx] == nds.ranks[worst] && cd[idx] < cd[worst]) {
          worst = idx
        }
      }
      worst
    }
    let _ = pool.remove(evict_idx)
  }
  pool
}

///|
/// Prune `candidates` down to `max_size` using layered non-dominated sorting followed by
/// iterative dynamic crowding-distance eviction (Kukkonen & Deb) on the splitting front.
pub fn[T] prune_by_crowding(
  candidates : Array[Candidate[T]],
  max_size : Int32,
  directions? : Array[Direction],
) -> Array[Candidate[T]] raise ParetoError {
  if max_size <= 0 {
    raise InvalidParameter("max_size must be positive")
  }
  if candidates.is_empty() {
    return []
  }
  let pts = candidates.map(fn(c) { c.objectives })
  let _ = normalize_matrix(pts, directions?)
  if candidates.length() <= max_size {
    return candidates.map(fn(c) {
      { objectives: c.objectives.copy(), payload: c.payload, }
    })
  }
  let nds = non_dominated_sort(pts, directions?)
  let selected : Array[Candidate[T]] = []
  for f in 0..<nds.fronts.length() {
    let front_idxs = nds.fronts[f]
    if selected.length() + front_idxs.length() <= max_size {
      for k in 0..<front_idxs.length() {
        let c = candidates[front_idxs[k]]
        selected.push({ objectives: c.objectives.copy(), payload: c.payload, })
      }
      if selected.length() == max_size {
        break
      }
    } else {
      let need = max_size - selected.length()
      let rem : Array[Candidate[T]] = []
      for k in 0..<front_idxs.length() {
        let c = candidates[front_idxs[k]]
        rem.push({ objectives: c.objectives.copy(), payload: c.payload, })
      }
      while rem.length() > need {
        let rem_pts = rem.map(fn(c) { c.objectives })
        let cd = crowding_distance(rem_pts)
        let mut worst = 0
        for i in 1..<cd.length() {
          if cd[i] < cd[worst] {
            worst = i
          }
        }
        let _ = rem.remove(worst)
      }
      for k in 0..<rem.length() {
        selected.push(rem[k])
      }
      break
    }
  }
  selected
}

///|
/// Prune this `ParetoArchive` in-place to at most `max_size` entries by greedy hypervolume contribution.
pub fn[T] ParetoArchive::prune_to_hypervolume(
  self : ParetoArchive[T],
  max_size : Int32,
  ref_point : Array[Double],
) -> Unit raise ParetoError {
  if self.items.length() <= max_size {
    if max_size <= 0 {
      raise InvalidParameter("max_size must be positive")
    }
    return
  }
  let kept = prune_by_hypervolume(
    self.items,
    max_size,
    ref_point,
    directions=self.directions,
  )
  let next_norms : Array[Array[Double]] = []
  for i in 0..<kept.length() {
    next_norms.push(
      normalize_point(kept[i].objectives, directions=self.directions),
    )
  }
  self.items = kept
  self.norm_items = next_norms
}

///|
/// Prune this `ParetoArchive` in-place to at most `max_size` entries using iterative dynamic crowding distance.
pub fn[T] ParetoArchive::prune_to_crowding(
  self : ParetoArchive[T],
  max_size : Int32,
) -> Unit raise ParetoError {
  if self.items.length() <= max_size {
    if max_size <= 0 {
      raise InvalidParameter("max_size must be positive")
    }
    return
  }
  let kept = prune_by_crowding(self.items, max_size, directions=self.directions)
  let next_norms : Array[Array[Double]] = []
  for i in 0..<kept.length() {
    next_norms.push(
      normalize_point(kept[i].objectives, directions=self.directions),
    )
  }
  self.items = kept
  self.norm_items = next_norms
}
