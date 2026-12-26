///|
/// Compare two vectors on their first `dim` components.
fn compare_min_prefix(
  a : Array[Double],
  b : Array[Double],
  dim : Int32,
) -> DominanceRelation {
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
/// Filter minimization vectors to unique non-dominated points over prefix `0..<dim`.
fn nds_min_unique_prefix(
  pts : Array[Array[Double]],
  dim : Int32,
) -> Array[Array[Double]] {
  let n = pts.length()
  if n <= 1 {
    return pts
  }
  let sorted = pts.copy()
  sorted.sort_by(fn(a, b) {
    for k in 0..<dim {
      if a[k] < b[k] {
        return -1
      } else if a[k] > b[k] {
        return 1
      }
    }
    0
  })
  let front : Array[Array[Double]] = []
  for i in 0..<n {
    let cand = sorted[i]
    let mut rejected = false
    let mut f = front.length() - 1
    while f >= 0 {
      let rel = compare_min_prefix(front[f], cand, dim)
      if rel == Dominates || rel == Equal {
        rejected = true
        break
      }
      f = f - 1
    }
    if !rejected {
      front.push(cand)
    }
  }
  front
}

///|
/// Recursive WFG (While, Bradstreet, Barone & Hingston, IEEE TEVC 2012) dimension-slicing solver
/// bottoming out at the `O(N log N)` 3D Fonseca-Paquete-Lopez plane sweep.
fn hv_wfg_rec(
  pts : Array[Array[Double]],
  nr : Array[Double],
  dim : Int32,
) -> Double {
  if pts.is_empty() {
    return 0.0
  }
  if dim == 1 {
    let mut best = pts[0][0]
    for i in 1..<pts.length() {
      if pts[i][0] < best {
        best = pts[i][0]
      }
    }
    return nr[0] - best
  }
  if pts.length() == 1 {
    let mut prod = 1.0
    for d in 0..<dim {
      prod = prod * (nr[d] - pts[0][d])
    }
    return prod
  }
  if dim == 2 {
    return hv_2d_raw(pts, nr[0], nr[1])
  }
  if dim == 3 {
    return hv_3d_raw(pts, nr[0], nr[1], nr[2])
  }
  let front = nds_min_unique_prefix(pts, dim)
  if front.length() == 1 {
    let mut prod = 1.0
    for d in 0..<dim {
      prod = prod * (nr[d] - front[0][d])
    }
    return prod
  }
  let last = dim - 1
  // Sort descending along coordinate `last` so all subsequent points satisfy `q[last] <= p[last]`,
  // factoring out the exact slice thickness `(nr[last] - p[last])` from `limitSet`!
  front.sort_by(fn(a, b) {
    if a[last] > b[last] {
      -1
    } else if a[last] < b[last] {
      1
    } else {
      0
    }
  })
  let m = front.length()
  let mut total = 0.0
  for k in 0..<m {
    let p = front[k]
    let dz = nr[last] - p[last]
    let mut base_slice = 1.0
    for d in 0..<last {
      base_slice = base_slice * (nr[d] - p[d])
    }
    if k == m - 1 {
      total = total + dz * base_slice
    } else {
      let limited : Array[Array[Double]] = []
      for q_idx in (k + 1)..<m {
        let q = front[q_idx]
        let row = Array::make(last, 0.0)
        for d in 0..<last {
          row[d] = if q[d] > p[d] { q[d] } else { p[d] }
        }
        limited.push(row)
      }
      let limited_nd = nds_min_unique_prefix(limited, last)
      let occluded = hv_wfg_rec(limited_nd, nr, last)
      let excl_slice = base_slice - occluded
      if excl_slice > 0.0 {
        total = total + dz * excl_slice
      }
    }
  }
  total
}

///|
/// Unified exact hypervolume indicator for arbitrary objective dimension `M >= 1`.
/// Dispatches to 1D interval scan, `O(N log N)` 2D sweep, `O(N log N)` 3D plane sweep,
/// or recursive WFG dimension slicing (`M >= 4`) terminating at 3D sweeps.
pub fn hypervolume(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (filtered, nr) = filter_strictly_inside_ref(points, ref_point, directions)
  hv_wfg_rec(filtered, nr, nr.length())
}

///|
/// Independent exact combinatorial inclusion-exclusion hypervolume solver for small fronts
/// (`<= 18` non-dominated points inside `ref_point`), serving as an exact mathematical reference oracle.
pub fn hypervolume_inclusion_exclusion(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  let (filtered, nr) = filter_strictly_inside_ref(points, ref_point, directions)
  let dim = nr.length()
  let front = nds_min_unique_prefix(filtered, dim)
  let m = front.length()
  if m == 0 {
    return 0.0
  }
  if m > 18 {
    raise InvalidParameter(
      "inclusion-exclusion oracle is restricted to <= 18 non-dominated points",
    )
  }
  let limit = 1 << m
  let corner = Array::make(dim, 0.0)
  let mut total = 0.0
  for mask in 1..<limit {
    let mut bits = 0
    let mut first = true
    for i in 0..<m {
      if ((mask >> i) & 1) == 1 {
        bits = bits + 1
        let p = front[i]
        if first {
          for d in 0..<dim {
            corner[d] = p[d]
          }
          first = false
        } else {
          for d in 0..<dim {
            if p[d] > corner[d] {
              corner[d] = p[d]
            }
          }
        }
      }
    }
    let mut box_vol = 1.0
    for d in 0..<dim {
      box_vol = box_vol * (nr[d] - corner[d])
    }
    if bits % 2 == 1 {
      total = total + box_vol
    } else {
      total = total - box_vol
    }
  }
  total
}
