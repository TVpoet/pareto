///|
/// Compute NSGA-II normalized crowding distances for a single front.
/// Boundary extremes in each non-degenerate objective receive `+Infinity`.
pub fn crowding_distance(
  front_points : Array[Array[Double]],
) -> Array[Double] raise ParetoError {
  let norm = normalize_matrix(front_points)
  let n = norm.length()
  let dim = norm[0].length()
  let inf = 1.0 / 0.0
  if n <= 2 {
    return Array::make(n, inf)
  }
  let dist = Array::make(n, 0.0)
  for m in 0..<dim {
    let ord = Array::makei(n, fn(i) { i })
    ord.sort_by(fn(i, j) {
      let a = norm[i][m]
      let b = norm[j][m]
      if a < b {
        -1
      } else if a > b {
        1
      } else if i < j {
        -1
      } else if i > j {
        1
      } else {
        0
      }
    })
    let f_min = norm[ord[0]][m]
    let f_max = norm[ord[n - 1]][m]
    let span = f_max - f_min
    dist[ord[0]] = inf
    dist[ord[n - 1]] = inf
    if span > 0.0 {
      for k in 1..<(n - 1) {
        let idx = ord[k]
        if !dist[idx].is_inf() {
          let gap = norm[ord[k + 1]][m] - norm[ord[k - 1]][m]
          dist[idx] = dist[idx] + gap / span
        }
      }
    }
  }
  dist
}
