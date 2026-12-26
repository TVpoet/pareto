///|
/// Result of Deb's fast non-dominated sorting across all Pareto layers.
#derive(Eq, Debug)
pub(all) struct NonDominatedSorting {
  fronts : Array[Array[Int32]]
  ranks : Array[Int32]
}

///|
/// Compare two rows in `norm` lexicographically, breaking ties by original index.
fn lex_index_cmp(norm : Array[Array[Double]], i : Int32, j : Int32) -> Int32 {
  let a = norm[i]
  let b = norm[j]
  for k in 0..<a.length() {
    if a[k] < b[k] {
      return -1
    } else if a[k] > b[k] {
      return 1
    }
  }
  if i < j {
    -1
  } else if i > j {
    1
  } else {
    0
  }
}

///|
/// Extract indices of the Rank-0 Pareto-optimal subset in ascending original index order.
/// Uses an `O(N log N)` sweep in 2D and lexicographically ordered elimination in general `M`-D.
pub fn pareto_front_indices(
  points : Array[Array[Double]],
  directions? : Array[Direction],
  keep_duplicates~ : Bool = false,
) -> Array[Int32] raise ParetoError {
  let norm = normalize_matrix(points, directions?)
  let n = norm.length()
  let dim = norm[0].length()
  let order = Array::makei(n, fn(i) { i })
  order.sort_by(fn(i, j) { lex_index_cmp(norm, i, j) })
  let front : Array[Int32] = []
  if dim == 1 {
    let best = norm[order[0]][0]
    front.push(order[0])
    if keep_duplicates {
      for k in 1..<n {
        let idx = order[k]
        if norm[idx][0] == best {
          front.push(idx)
        } else {
          break
        }
      }
    }
    front.sort()
    return front
  }
  if dim == 2 {
    let mut best_y = 1.0 / 0.0
    let mut last_x = -1.0 / 0.0
    let mut last_y = 1.0 / 0.0
    for k in 0..<n {
      let idx = order[k]
      let x = norm[idx][0]
      let y = norm[idx][1]
      if y < best_y {
        front.push(idx)
        best_y = y
        last_x = x
        last_y = y
      } else if keep_duplicates && x == last_x && y == last_y {
        front.push(idx)
      }
    }
    front.sort()
    return front
  }
  for k in 0..<n {
    let idx = order[k]
    let cand = norm[idx]
    let mut rejected = false
    // Check from most recently accepted front member backwards for fast short-circuiting.
    let mut f_pos = front.length() - 1
    while f_pos >= 0 {
      let rel = compare_min_raw(norm[front[f_pos]], cand)
      if rel == Dominates || (rel == Equal && !keep_duplicates) {
        rejected = true
        break
      }
      f_pos = f_pos - 1
    }
    if !rejected {
      front.push(idx)
    }
  }
  front.sort()
  front
}

///|
/// Return defensive copies of the non-dominated objective vectors in original input order.
pub fn pareto_front(
  points : Array[Array[Double]],
  directions? : Array[Direction],
  keep_duplicates~ : Bool = false,
) -> Array[Array[Double]] raise ParetoError {
  let idxs = pareto_front_indices(points, directions?, keep_duplicates~)
  let out : Array[Array[Double]] = []
  for i in 0..<idxs.length() {
    out.push(points[idxs[i]].copy())
  }
  out
}

///|
/// Partition `points` into successive Pareto layers (`Rank 0`, `Rank 1`, ...) using
/// Deb's Fast Non-Dominated Sorting algorithm with symmetric pairwise comparison.
pub fn non_dominated_sort(
  points : Array[Array[Double]],
  directions? : Array[Direction],
) -> NonDominatedSorting raise ParetoError {
  let norm = normalize_matrix(points, directions?)
  let n = norm.length()
  let dom_count = Array::make(n, 0)
  let dominated_sets : Array[Array[Int32]] = Array::makei(n, fn(_) { [] })
  for i in 0..<n {
    for j in (i + 1)..<n {
      match compare_min_raw(norm[i], norm[j]) {
        Dominates => {
          dominated_sets[i].push(j)
          dom_count[j] = dom_count[j] + 1
        }
        DominatedBy => {
          dominated_sets[j].push(i)
          dom_count[i] = dom_count[i] + 1
        }
        NonDominated | Equal => ()
      }
    }
  }
  let ranks = Array::make(n, -1)
  let fronts : Array[Array[Int32]] = []
  let mut current : Array[Int32] = []
  for i in 0..<n {
    if dom_count[i] == 0 {
      ranks[i] = 0
      current.push(i)
    }
  }
  let mut rank = 0
  while !current.is_empty() {
    fronts.push(current)
    let next : Array[Int32] = []
    for k in 0..<current.length() {
      let p = current[k]
      let children = dominated_sets[p]
      for c in 0..<children.length() {
        let q = children[c]
        dom_count[q] = dom_count[q] - 1
        if dom_count[q] == 0 {
          ranks[q] = rank + 1
          next.push(q)
        }
      }
    }
    next.sort()
    current = next
    rank = rank + 1
  }
  { fronts, ranks, }
}
