///|
test "exact 2D hypervolume with overlapping staircases, duplicates and outside points" {
  // Union of [2, 10]x[8, 10] (16) and [6, 10]x[3, 10] (28) minus [6, 10]x[8, 10] (8) = 36
  let pts = [
    [6.0, 3.0],
    [2.0, 8.0],
    [2.0, 8.0], // duplicate
    [7.0, 9.0], // dominated
    [12.0, 1.0], // outside ref_x
    [1.0, 10.0], // on ref_y boundary -> 0 thickness
  ]
  let hv = @pareto.hypervolume_2d(pts, [10.0, 10.0])
  assert_true((hv - 36.0).abs() < 1.0e-12)
  assert_eq(@pareto.hypervolume_2d([], [10.0, 10.0]), 0.0)
}

///|
test "exact 3D plane-sweep hypervolume verified by 3-box inclusion-exclusion" {
  // Reference point r = [10, 10, 10]
  // Box A = [2,10]x[6,10]x[4,10] -> 8 * 4 * 6 = 192
  // Box B = [5,10]x[2,10]x[6,10] -> 5 * 8 * 4 = 160
  // Box C = [7,10]x[5,10]x[1,10] -> 3 * 5 * 9 = 135
  // A cap B = [5,10]x[6,10]x[6,10] -> 5 * 4 * 4 = 80
  // A cap C = [7,10]x[6,10]x[4,10] -> 3 * 4 * 6 = 72
  // B cap C = [7,10]x[5,10]x[6,10] -> 3 * 5 * 4 = 60
  // A cap B cap C = [7,10]x[6,10]x[6,10] -> 3 * 4 * 4 = 48
  // Exact Union = (192 + 160 + 135) - (80 + 72 + 60) + 48 = 487 - 212 + 48 = 323
  let pts = [
    [2.0, 6.0, 4.0],
    [5.0, 2.0, 6.0],
    [7.0, 5.0, 1.0],
    [5.0, 2.0, 6.0], // duplicate
    [6.0, 7.0, 7.0], // dominated interior point
    [10.0, 1.0, 1.0], // touches reference face -> 0 volume
  ]
  let hv = @pareto.hypervolume_3d(pts, [10.0, 10.0, 10.0])
  assert_true((hv - 323.0).abs() < 1.0e-11)
}

///|
test "3D hypervolume invariance under objective permutation and mixed directions" {
  let pts = [[1.0, 4.0, 7.0], [3.0, 2.0, 6.0], [5.0, 5.0, 2.0], [2.0, 6.0, 3.0]]
  let r = [10.0, 10.0, 10.0]
  let hv_xyz = @pareto.hypervolume_3d(pts, r)
  let pts_zxy = pts.map(fn(p) { [p[2], p[0], p[1]] })
  let hv_zxy = @pareto.hypervolume_3d(pts_zxy, r)
  let pts_yzx = pts.map(fn(p) { [p[1], p[2], p[0]] })
  let hv_yzx = @pareto.hypervolume_3d(pts_yzx, r)
  assert_true((hv_xyz - hv_zxy).abs() < 1.0e-11)
  assert_true((hv_xyz - hv_yzx).abs() < 1.0e-11)

  // Flip objective 0 to Maximize: p0 -> -p0, r0 -> -10.0 preserves exact box side lengths
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let pts_mixed = pts.map(fn(p) { [-p[0], p[1], p[2]] })
  let hv_mixed = @pareto.hypervolume_3d(
    pts_mixed,
    [-10.0, 10.0, 10.0],
    directions=dirs,
  )
  assert_true((hv_xyz - hv_mixed).abs() < 1.0e-11)
}
