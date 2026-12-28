///|
/// Iteratively prune `candidates` down to `max_size` using greedy minimum exclusive-hypervolume eviction
/// (SMS-EMOA environmental selection), breaking zero-contribution ties by non-dominated rank and
/// per-front crowding distance within the worst tied Pareto layer.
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
  let _ = resolve_directions(ref_point.length(), directions)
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
    let tie_tol = min_c * 1.0e-12
    let tied : Array[Int32] = []
    for i in 0..<contribs.length() {
      if contribs[i] - min_c <= tie_tol {
        tied.push(i)
      }
    }
    let evict_idx = if tied.length() == 1 {
      tied[0]
    } else {
      let nds = non_dominated_sort(pts, directions?)
      let mut max_rank = nds.ranks[tied[0]]
      for k in 1..<tied.length() {
        let r = nds.ranks[tied[k]]
        if r > max_rank {
          max_rank = r
        }
      }
      let worst_tied : Array[Int32] = []
      for k in 0..<tied.length() {
        let idx = tied[k]
        if nds.ranks[idx] == max_rank {
          worst_tied.push(idx)
        }
      }
      if worst_tied.length() == 1 {
        worst_tied[0]
      } else {
        let front_idxs = nds.fronts[max_rank]
        let front_pts = front_idxs.map(fn(idx) { pts[idx] })
        let front_cd = crowding_distance(front_pts, directions?)
        let cd_by_pool = Array::make(pts.length(), 0.0)
        for f_pos in 0..<front_idxs.length() {
          cd_by_pool[front_idxs[f_pos]] = front_cd[f_pos]
        }
        let mut worst = worst_tied[0]
        for k in 1..<worst_tied.length() {
          let idx = worst_tied[k]
          if cd_by_pool[idx] < cd_by_pool[worst] {
            worst = idx
          }
        }
        worst
      }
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
  match directions {
    Some(dirs) => if dirs.is_empty() { raise EmptyObjectives }
    None => ()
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
        let cd = crowding_distance(rem_pts, directions?)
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
  if max_size <= 0 {
    raise InvalidParameter("max_size must be positive")
  }
  validate_point(ref_point)
  if ref_point.length() != self.directions.length() {
    raise DimensionMismatch(
      expected=self.directions.length(),
      actual=ref_point.length(),
    )
  }
  if self.items.length() <= max_size {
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
  if max_size <= 0 {
    raise InvalidParameter("max_size must be positive")
  }
  if self.items.length() <= max_size {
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
