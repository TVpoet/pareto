///|
test "2D and 3D pareto front extraction with duplicate control" {
  let pts2d = [
    [1.0, 4.0],
    [2.0, 2.0],
    [2.0, 2.0],
    [3.0, 3.0],
    [4.0, 1.0],
    [2.5, 2.5],
  ]
  assert_eq(@pareto.pareto_front_indices(pts2d), [0, 1, 4])
  assert_eq(@pareto.pareto_front_indices(pts2d, keep_duplicates=true), [
    0, 1, 2, 4,
  ])
  let pts3d = [
    [1.0, 2.0, 3.0],
    [1.0, 2.0, 3.0],
    [2.0, 1.0, 3.0],
    [2.0, 2.0, 4.0],
    [3.0, 3.0, 1.0],
  ]
  assert_eq(@pareto.pareto_front_indices(pts3d), [0, 2, 4])
  assert_eq(@pareto.pareto_front_indices(pts3d, keep_duplicates=true), [
    0, 1, 2, 4,
  ])
  let front_vecs = @pareto.pareto_front(pts2d)
  assert_eq(front_vecs, [[1.0, 4.0], [2.0, 2.0], [4.0, 1.0]])
}

///|
test "multi-layer fast non-dominated sorting invariants" {
  let pts = [
    [1.0, 3.0], // 0 -> rank 0
    [2.0, 2.0], // 1 -> rank 0
    [3.0, 1.0], // 2 -> rank 0
    [2.0, 4.0], // 3 -> rank 1 (dominated by 0, 1)
    [3.0, 3.0], // 4 -> rank 1 (dominated by 1, 2)
    [4.0, 4.0], // 5 -> rank 2 (dominated by 3, 4 and rank 0)
  ]
  let res = @pareto.non_dominated_sort(pts)
  assert_eq(res.fronts, [[0, 1, 2], [3, 4], [5]])
  assert_eq(res.ranks, [0, 0, 0, 1, 1, 2])
}

///|
test "non-dominated sorting under mixed optimization directions" {
  // Maximize throughput, minimize latency
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let pts = [
    [500.0, 10.0], // 0 -> dominated by 1
    [600.0, 8.0], // 1 -> rank 0
    [800.0, 15.0], // 2 -> rank 0
    [400.0, 20.0], // 3 -> rank 2
  ]
  let res = @pareto.non_dominated_sort(pts, directions=dirs)
  assert_eq(res.fronts, [[1, 2], [0], [3]])
  assert_eq(@pareto.pareto_front_indices(pts, directions=dirs), [1, 2])
}

///|
test "crowding distance calculation and flat-objective degeneracy safety" {
  let front = [[0.0, 10.0], [2.0, 6.0], [6.0, 2.0], [10.0, 0.0]]
  let cd = @pareto.crowding_distance(front)
  assert_true(cd[0].is_inf())
  assert_true(cd[3].is_inf())
  // For index 1 ([2, 6]): dx = (6 - 0)/10 = 0.6, dy = (10 - 2)/10 = 0.8 -> 1.4
  assert_true((cd[1] - 1.4).abs() < 1.0e-12)
  // For index 2 ([6, 2]): dx = (10 - 2)/10 = 0.8, dy = (6 - 0)/10 = 0.6 -> 1.4
  assert_true((cd[2] - 1.4).abs() < 1.0e-12)

  // Degenerate constant second objective must not produce NaN
  let flat_front = [[0.0, 5.0], [3.0, 5.0], [10.0, 5.0]]
  let cd_flat = @pareto.crowding_distance(flat_front)
  assert_false(cd_flat[1].is_nan())
  assert_true((cd_flat[1] - 1.0).abs() < 1.0e-12)
}
