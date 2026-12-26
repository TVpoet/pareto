///|
/// Compute the exact exclusive hypervolume contribution `HV(S, r) - HV(S \ {i}, r)` for each point `i` in `points`.
/// Properly accounts for dominated points (including second-layer shadow effects), duplicate copies (0 exclusive contribution),
/// and points outside `ref_point`.
pub fn hypervolume_contributions(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Array[Double] raise ParetoError {
  validate_point(ref_point)
  let dim = ref_point.length()
  let n = points.length()
  if n == 0 {
    return []
  }
  let dirs = resolve_directions(dim, directions)
  let nr = normalize_point(ref_point, directions=dirs)
  let norms : Array[Array[Double]] = []
  let inside = Array::make(n, true)
  for i in 0..<n {
    let p = points[i]
    validate_point(p)
    if p.length() != dim {
      raise DimensionMismatch(expected=dim, actual=p.length())
    }
    let np = normalize_point(p, directions=dirs)
    for d in 0..<dim {
      if np[d] >= nr[d] {
        inside[i] = false
        break
      }
    }
    norms.push(np)
  }
  let contribs = Array::make(n, 0.0)
  let active_idxs : Array[Int32] = []
  for i in 0..<n {
    if inside[i] {
      active_idxs.push(i)
    }
  }
  if active_idxs.is_empty() {
    return contribs
  }

  // Fast O(N log N) exact path for 2D when all active points form a strict non-dominated front without duplicates.
  if dim == 2 && active_idxs.length() >= 2 {
    let ord = active_idxs.copy()
    ord.sort_by(fn(i, j) {
      let a = norms[i]
      let b = norms[j]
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
    let mut strictly_staircase = true
    for k in 1..<ord.length() {
      let prev = norms[ord[k - 1]]
      let curr = norms[ord[k]]
      if !(prev[0] < curr[0] && prev[1] > curr[1]) {
        strictly_staircase = false
        break
      }
    }
    if strictly_staircase {
      let m = ord.length()
      for k in 0..<m {
        let idx = ord[k]
        let next_x = if k + 1 < m { norms[ord[k + 1]][0] } else { nr[0] }
        let prev_y = if k > 0 { norms[ord[k - 1]][1] } else { nr[1] }
        contribs[idx] = (next_x - norms[idx][0]) * (prev_y - norms[idx][1])
      }
      return contribs
    }
  }

  // General exact WFG `limitSet` exclusive contribution for any dimension M >= 1 and arbitrary point configuration.
  for a in 0..<active_idxs.length() {
    let i = active_idxs[a]
    let pi = norms[i]
    let mut dominated_or_dup = false
    for b in 0..<active_idxs.length() {
      if a != b {
        let rel = compare_min_raw(norms[active_idxs[b]], pi)
        if rel == Dominates || rel == Equal {
          dominated_or_dup = true
          break
        }
      }
    }
    if !dominated_or_dup {
      let mut box_vol = 1.0
      for d in 0..<dim {
        box_vol = box_vol * (nr[d] - pi[d])
      }
      let limited : Array[Array[Double]] = []
      for b in 0..<active_idxs.length() {
        if a != b {
          let q = norms[active_idxs[b]]
          let row = Array::make(dim, 0.0)
          for d in 0..<dim {
            row[d] = if q[d] > pi[d] { q[d] } else { pi[d] }
          }
          limited.push(row)
        }
      }
      let limited_nd = nds_min_unique_prefix(limited, dim)
      let shared_vol = hv_wfg_rec(limited_nd, nr, dim)
      let excl = box_vol - shared_vol
      contribs[i] = if excl > 0.0 { excl } else { 0.0 }
    }
  }
  contribs
}

///|
/// Return `(index, exclusive_contribution)` for the point with the smallest exclusive hypervolume contribution.
pub fn least_hypervolume_contributor(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> (Int32, Double) raise ParetoError {
  if points.is_empty() {
    raise EmptyFront
  }
  let contribs = hypervolume_contributions(points, ref_point, directions?)
  let mut best_idx = 0
  let mut best_val = contribs[0]
  for i in 1..<contribs.length() {
    if contribs[i] < best_val {
      best_val = contribs[i]
      best_idx = i
    }
  }
  (best_idx, best_val)
}
