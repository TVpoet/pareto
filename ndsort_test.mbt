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

  // Degenerate constant second objective must not produce NaN or grant +Inf to interior points
  let flat_front = [[0.0, 5.0], [3.0, 5.0], [10.0, 5.0]]
  let cd_flat = @pareto.crowding_distance(flat_front)
  assert_false(cd_flat[1].is_nan())
  assert_true((cd_flat[1] - 1.0).abs() < 1.0e-12)

  // Permutation equivariance on 3D non-dominated front with flat f2 = 5.0: interior point at index 2 stays finite (2.0)
  let flat_permuted = [[0.0, 10.0, 5.0], [10.0, 0.0, 5.0], [3.0, 7.0, 5.0]]
  let cd_perm = @pareto.crowding_distance(flat_permuted)
  assert_true(cd_perm[0].is_inf() && cd_perm[1].is_inf())
  assert_false(cd_perm[2].is_inf())
  assert_true((cd_perm[2] - 2.0).abs() < 1.0e-12)

  // All-duplicate front (span == 0 in every objective) assigns 0.0 crowding distance everywhere
  assert_eq(@pareto.crowding_distance([[2.0, 2.0], [2.0, 2.0], [2.0, 2.0]]), [
    0.0, 0.0, 0.0,
  ])

  // Opposite-sign near-DBL_MAX finite spans must not overflow gap/span into Inf/Inf = NaN
  let extreme_span = [[-1.0e308, 1.0e308], [0.0, 0.0], [1.0e308, -1.0e308]]
  let cd_ext = @pareto.crowding_distance(extreme_span)
  assert_true(cd_ext[0].is_inf() && cd_ext[2].is_inf())
  assert_false(cd_ext[1].is_nan())
  assert_true((cd_ext[1] - 2.0).abs() < 1.0e-12)
}

///|
test "crowding_distance optional directions support, boundary tie priority and validation" {
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  // Index 0 and 1 tie at best Maximize objective (100.0); canonical minimization (-100.0)
  // ensures earliest best boundary index 0 receives +Infinity on objective 0!
  let tied_front = [
    [100.0, 5.0], // 0: best f0 (-100), interior f1 (5) -> must get +Inf as primary f0 boundary
    [100.0, 8.0], // 1: tied f0 (-100), worst f1 (8) -> gets +Inf from f1 max boundary
    [70.0, 3.0], // 2: interior on both objectives
    [40.0, 1.0], // 3: worst f0 (-40) and best f1 (1) -> +Inf
  ]
  let cd = @pareto.crowding_distance(tied_front, directions=dirs)
  assert_true(cd[0].is_inf())
  assert_false(@pareto.crowding_distance(tied_front)[0].is_inf())
  assert_true(cd[1].is_inf())
  assert_true(cd[3].is_inf())
  // For index 2 ([70, 3]): in canonical min space [-70, 3]:
  // f0 sorted: [-100 (0), -100 (1), -70 (2), -40 (3)] -> gap = (-40 - (-100))/60 = 1.0
  // f1 sorted: [1 (3), 3 (2), 5 (0), 8 (1)] -> gap = (5 - 1)/7 = 4/7
  let expected_cd2 = 1.0 + 4.0 / 7.0
  assert_true((cd[2] - expected_cd2).abs() < 1.0e-12)

  // Dimension mismatch must be caught even when n <= 2
  let bad_cd : Result[Array[Double], @pareto.ParetoError] = Ok(
    @pareto.crowding_distance([[10.0, 2.0]], directions=[
      @pareto.Maximize,
      @pareto.Minimize,
      @pareto.Minimize,
    ]),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_cd, Err(@pareto.DimensionMismatch(expected=2, actual=3)))
}
