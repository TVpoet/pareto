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
/// Arena-backed deterministic AVL tree maintaining an active 2D non-dominated staircase
/// (`x` strictly ascending, `y` strictly descending) with strict worst-case `O(log N)`
/// predecessor/lower-bound queries, insertions, and deletions.
priv struct StaircaseAvl {
  xs : Array[Double]
  ys : Array[Double]
  left : Array[Int32]
  right : Array[Int32]
  height : Array[Int32]
  free_list : Array[Int32]
  mut root : Int32
  mut area_2d : Double
}

///|
fn staircase_avl_new() -> StaircaseAvl {
  {
    xs: [],
    ys: [],
    left: [],
    right: [],
    height: [],
    free_list: [],
    root: -1,
    area_2d: 0.0,
  }
}

///|
fn avl_alloc(tree : StaircaseAvl, x : Double, y : Double) -> Int32 {
  if !tree.free_list.is_empty() {
    let last = tree.free_list.length() - 1
    let idx = tree.free_list.remove(last)
    tree.xs[idx] = x
    tree.ys[idx] = y
    tree.left[idx] = -1
    tree.right[idx] = -1
    tree.height[idx] = 1
    idx
  } else {
    let idx = tree.xs.length()
    tree.xs.push(x)
    tree.ys.push(y)
    tree.left.push(-1)
    tree.right.push(-1)
    tree.height.push(1)
    idx
  }
}

///|
fn avl_h(tree : StaircaseAvl, node : Int32) -> Int32 {
  if node < 0 {
    0
  } else {
    tree.height[node]
  }
}

///|
fn avl_update(tree : StaircaseAvl, node : Int32) -> Unit {
  let hl = avl_h(tree, tree.left[node])
  let hr = avl_h(tree, tree.right[node])
  tree.height[node] = (if hl > hr { hl } else { hr }) + 1
}

///|
fn avl_balance_factor(tree : StaircaseAvl, node : Int32) -> Int32 {
  avl_h(tree, tree.left[node]) - avl_h(tree, tree.right[node])
}

///|
fn avl_rotate_right(tree : StaircaseAvl, y : Int32) -> Int32 {
  let x = tree.left[y]
  let t2 = tree.right[x]
  tree.right[x] = y
  tree.left[y] = t2
  avl_update(tree, y)
  avl_update(tree, x)
  x
}

///|
fn avl_rotate_left(tree : StaircaseAvl, x : Int32) -> Int32 {
  let y = tree.right[x]
  let t2 = tree.left[y]
  tree.left[y] = x
  tree.right[x] = t2
  avl_update(tree, x)
  avl_update(tree, y)
  y
}

///|
fn avl_rebalance(tree : StaircaseAvl, node : Int32) -> Int32 {
  avl_update(tree, node)
  let bf = avl_balance_factor(tree, node)
  if bf > 1 {
    let l = tree.left[node]
    if avl_balance_factor(tree, l) < 0 {
      tree.left[node] = avl_rotate_left(tree, l)
    }
    return avl_rotate_right(tree, node)
  }
  if bf < -1 {
    let r = tree.right[node]
    if avl_balance_factor(tree, r) > 0 {
      tree.right[node] = avl_rotate_right(tree, r)
    }
    return avl_rotate_left(tree, node)
  }
  node
}

///|
fn avl_insert_node(
  tree : StaircaseAvl,
  node : Int32,
  new_node : Int32,
) -> Int32 {
  if node < 0 {
    return new_node
  }
  if tree.xs[new_node] < tree.xs[node] {
    tree.left[node] = avl_insert_node(tree, tree.left[node], new_node)
  } else {
    tree.right[node] = avl_insert_node(tree, tree.right[node], new_node)
  }
  avl_rebalance(tree, node)
}

///|
fn avl_extract_min(tree : StaircaseAvl, node : Int32) -> (Int32, Int32) {
  if tree.left[node] < 0 {
    let r = tree.right[node]
    tree.right[node] = -1
    tree.height[node] = 1
    (node, r)
  } else {
    let (min_node, new_left) = avl_extract_min(tree, tree.left[node])
    tree.left[node] = new_left
    (min_node, avl_rebalance(tree, node))
  }
}

///|
fn avl_delete_key(tree : StaircaseAvl, node : Int32, key_x : Double) -> Int32 {
  if node < 0 {
    return -1
  }
  if key_x < tree.xs[node] {
    tree.left[node] = avl_delete_key(tree, tree.left[node], key_x)
    return avl_rebalance(tree, node)
  }
  if key_x > tree.xs[node] {
    tree.right[node] = avl_delete_key(tree, tree.right[node], key_x)
    return avl_rebalance(tree, node)
  }
  let l = tree.left[node]
  let r = tree.right[node]
  tree.left[node] = -1
  tree.right[node] = -1
  tree.free_list.push(node)
  if l < 0 {
    return r
  }
  if r < 0 {
    return l
  }
  let (succ, new_right) = avl_extract_min(tree, r)
  tree.left[succ] = l
  tree.right[succ] = new_right
  avl_rebalance(tree, succ)
}

///|
/// Return node with largest `x <= nx`, or `-1` if none exists.
fn avl_floor(tree : StaircaseAvl, nx : Double) -> Int32 {
  let mut cur = tree.root
  let mut ans = -1
  while cur >= 0 {
    if tree.xs[cur] <= nx {
      ans = cur
      cur = tree.right[cur]
    } else {
      cur = tree.left[cur]
    }
  }
  ans
}

///|
/// Return node with largest `x < nx`, or `-1` if none exists.
fn avl_strict_pred(tree : StaircaseAvl, nx : Double) -> Int32 {
  let mut cur = tree.root
  let mut ans = -1
  while cur >= 0 {
    if tree.xs[cur] < nx {
      ans = cur
      cur = tree.right[cur]
    } else {
      cur = tree.left[cur]
    }
  }
  ans
}

///|
/// Return node with smallest `x >= nx`, or `-1` if none exists.
fn avl_lower_bound(tree : StaircaseAvl, nx : Double) -> Int32 {
  let mut cur = tree.root
  let mut ans = -1
  while cur >= 0 {
    if tree.xs[cur] >= nx {
      ans = cur
      cur = tree.left[cur]
    } else {
      cur = tree.right[cur]
    }
  }
  ans
}

///|
/// Insert `(nx, ny)` into the AVL-backed active 2D non-dominated staircase (`x` strictly ascending,
/// `y` strictly descending) and accumulate the exact newly dominated non-negative area strip gain wrt `(rx, ry)`.
fn staircase_insert_2d(
  tree : StaircaseAvl,
  nx : Double,
  ny : Double,
  rx : Double,
  ry : Double,
) -> Unit {
  let fl = avl_floor(tree, nx)
  if fl >= 0 && tree.ys[fl] <= ny {
    return
  }
  let sp = avl_strict_pred(tree, nx)
  let y_top = if sp >= 0 { tree.ys[sp] } else { ry }
  let mut cur_x = nx
  let mut cur_y = y_top
  let mut delta_area = 0.0
  while true {
    let cand = avl_lower_bound(tree, nx)
    if cand < 0 {
      delta_area = delta_area + (rx - cur_x) * (cur_y - ny)
      break
    }
    let cx = tree.xs[cand]
    let cy = tree.ys[cand]
    if cy < ny {
      delta_area = delta_area + (cx - cur_x) * (cur_y - ny)
      break
    }
    delta_area = delta_area + (cx - cur_x) * (cur_y - ny)
    cur_x = cx
    cur_y = cy
    tree.root = avl_delete_key(tree, tree.root, cx)
  }
  let new_node = avl_alloc(tree, nx, ny)
  tree.root = avl_insert_node(tree, tree.root, new_node)
  tree.area_2d = tree.area_2d + delta_area
}

///|
/// Exact strict worst-case `O(N log N)` 3D plane-sweep hypervolume (Fonseca, Paquete & Lopez-Ibanez)
/// on already-normalized minimization points strictly inside `(rx, ry, rz)`.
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
  let tree = staircase_avl_new()
  let mut volume = 0.0
  let n = pts.length()
  for k in 0..<n {
    if k > 0 {
      let dz = pts[k][2] - pts[k - 1][2]
      if dz > 0.0 {
        volume = volume + tree.area_2d * dz
      }
    }
    staircase_insert_2d(tree, pts[k][0], pts[k][1], rx, ry)
  }
  volume + tree.area_2d * (rz - pts[n - 1][2])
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
/// Compute the exact 3D dominated hypervolume of `points` bounded by `ref_point` in strict
/// worst-case `O(N log N)` time via Fonseca-Paquete-Lopez plane sweep with an AVL-maintained 2D active staircase.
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
