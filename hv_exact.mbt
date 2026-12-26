///|
/// Normalize `ref_point` and keep only normalized points strictly dominating `ref_point` (`p'_j < r'_j` for all `j`).
fn filter_strictly_inside_ref(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions : Array[Direction]?,
) -> (Array[Array[Double]], Array[Double]) raise ParetoError {
  validate_point(ref_point)
  let dim = ref_point.length()
  let dirs = resolve_directions(dim, directions)
  let nr = normalize_point(ref_point, directions=dirs)
  let filtered : Array[Array[Double]] = []
  for i in 0..<points.length() {
    let p = points[i]
    validate_point(p)
    if p.length() != dim {
      raise DimensionMismatch(expected=dim, actual=p.length())
    }
    let np = normalize_point(p, directions=dirs)
    let mut inside = true
    for j in 0..<dim {
      if np[j] >= nr[j] {
        inside = false
        break
      }
    }
    if inside {
      filtered.push(np)
    }
  }
  (filtered, nr)
}

///|
/// Exact `O(N log N)` 2D dominated hypervolume on already-normalized minimization points
/// strictly inside `(rx, ry)`.
fn hv_2d_raw(
  filtered : Array[Array[Double]],
  rx : Double,
  ry : Double,
) -> Double {
  if filtered.is_empty() {
    return 0.0
  }
  let pts = filtered.copy()
  pts.sort_by(fn(a, b) {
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
  let mut min_y = ry
  let mut area = 0.0
  for i in 0..<pts.length() {
    let x = pts[i][0]
    let y = pts[i][1]
    if y < min_y {
      area = area + (rx - x) * (min_y - y)
      min_y = y
    }
  }
  area
}

///|
/// Insert `(nx, ny)` into an active 2D non-dominated staircase (`x` strictly ascending, `y` strictly descending)
/// and return the updated exact dominated area wrt `(rx, ry)`.
fn staircase_insert_2d(
  stair : Array[(Double, Double)],
  area_2d : Double,
  nx : Double,
  ny : Double,
  rx : Double,
  ry : Double,
) -> (Array[(Double, Double)], Double) {
  let m = stair.length()
  // Binary search first index `ins` with `stair[ins].0 >= nx`
  let mut lo = 0
  let mut hi = m
  while lo < hi {
    let mid = (lo + hi) / 2
    if stair[mid].0 < nx {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  let ins = lo
  if ins > 0 && stair[ins - 1].1 <= ny {
    return (stair, area_2d)
  }
  if ins < m && stair[ins].0 == nx && stair[ins].1 <= ny {
    return (stair, area_2d)
  }
  let mut end = ins
  while end < m && stair[end].1 >= ny {
    end = end + 1
  }
  let mut old_local = 0.0
  if ins > 0 {
    let old_next_x = if ins < m { stair[ins].0 } else { rx }
    old_local = old_local +
      (old_next_x - stair[ins - 1].0) * (ry - stair[ins - 1].1)
  }
  for t in ins..<end {
    let tx1 = if t + 1 < m { stair[t + 1].0 } else { rx }
    old_local = old_local + (tx1 - stair[t].0) * (ry - stair[t].1)
  }
  let right_x = if end < m { stair[end].0 } else { rx }
  let mut new_local = (right_x - nx) * (ry - ny)
  if ins > 0 {
    new_local = new_local + (nx - stair[ins - 1].0) * (ry - stair[ins - 1].1)
  }
  let next_stair : Array[(Double, Double)] = []
  for i in 0..<ins {
    next_stair.push(stair[i])
  }
  next_stair.push((nx, ny))
  for i in end..<m {
    next_stair.push(stair[i])
  }
  (next_stair, area_2d - old_local + new_local)
}

///|
/// Exact 3D plane-sweep hypervolume (Fonseca, Paquete & Lopez-Ibanez) on already-normalized
/// minimization points strictly inside `(rx, ry, rz)`.
fn hv_3d_raw(
  filtered : Array[Array[Double]],
  rx : Double,
  ry : Double,
  rz : Double,
) -> Double {
  if filtered.is_empty() {
    return 0.0
  }
  let pts = filtered.copy()
  pts.sort_by(fn(a, b) {
    if a[2] < b[2] {
      -1
    } else if a[2] > b[2] {
      1
    } else if a[0] < b[0] {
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
  let mut stair : Array[(Double, Double)] = []
  let mut area_2d = 0.0
  let mut volume = 0.0
  let n = pts.length()
  for k in 0..<n {
    if k > 0 {
      let dz = pts[k][2] - pts[k - 1][2]
      if dz > 0.0 {
        volume = volume + area_2d * dz
      }
    }
    let (ns, na) = staircase_insert_2d(
      stair,
      area_2d,
      pts[k][0],
      pts[k][1],
      rx,
      ry,
    )
    stair = ns
    area_2d = na
  }
  volume + area_2d * (rz - pts[n - 1][2])
}

///|
/// Compute the exact 2D dominated hypervolume of `points` bounded by `ref_point` in `O(N log N)` time.
pub fn hypervolume_2d(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  if ref_point.length() != 2 {
    raise DimensionMismatch(expected=2, actual=ref_point.length())
  }
  let (filtered, nr) = filter_strictly_inside_ref(points, ref_point, directions)
  hv_2d_raw(filtered, nr[0], nr[1])
}

///|
/// Compute the exact 3D dominated hypervolume of `points` bounded by `ref_point`
/// via Fonseca-Paquete-Lopez plane sweep along the third objective.
pub fn hypervolume_3d(
  points : Array[Array[Double]],
  ref_point : Array[Double],
  directions? : Array[Direction],
) -> Double raise ParetoError {
  if ref_point.length() != 3 {
    raise DimensionMismatch(expected=3, actual=ref_point.length())
  }
  let (filtered, nr) = filter_strictly_inside_ref(points, ref_point, directions)
  hv_3d_raw(filtered, nr[0], nr[1], nr[2])
}
