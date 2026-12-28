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

///|
test "3D AVL staircase discrete coordinate ties, partial/bulk evictions and inclusion-exclusion match" {
  // Empty and all-outside / boundary cases
  assert_eq(@pareto.hypervolume_3d([], [10.0, 10.0, 10.0]), 0.0)
  assert_eq(
    @pareto.hypervolume_3d(
      [[10.0, 2.0, 2.0], [1.0, 10.0, 2.0], [1.0, 2.0, 12.0]],
      [10.0, 10.0, 10.0],
    ),
    0.0,
  )

  // Discrete tie-heavy cloud exercising shared x, shared y, shared z planes,
  // progressive same-x y-reduction, progressive same-y x-reduction, and multi-node eviction
  let tie_pts = [
    [2.0, 8.0, 1.0],
    [4.0, 6.0, 1.0], // shared z=1 plane
    [6.0, 4.0, 1.0], // shared z=1 plane
    [8.0, 2.0, 1.0],
    [4.0, 3.0, 2.5], // same x=4.0 with smaller y -> evicts (4,6) and (6,4)
    [3.0, 3.0, 3.5], // same y=3.0 with smaller x -> evicts (4,3)
    [3.0, 5.0, 4.0], // same x=3.0 but larger y -> dominated by active (3,3)
    [5.0, 3.0, 4.0], // same y=3.0 but larger x -> dominated by active (3,3)
    [1.0, 1.0, 7.0], // late bulk dominator evicting entire active 2D staircase
    [1.0, 1.0, 7.0], // exact duplicate at final z plane
  ]
  let ref3 = [10.0, 10.0, 10.0]
  let hv_avl = @pareto.hypervolume_3d(tie_pts, ref3)
  let hv_ie = @pareto.hypervolume_inclusion_exclusion(tie_pts, ref3)
  assert_true((hv_avl - hv_ie).abs() < 1.0e-10)
}

///|
test "3D AVL staircase adversarial spine rotations, 6-axis permutation invariance and 2016-point scaling" {
  // 320-point adversarial cloud: right-spine growth, left-spine growth, equal-z interleaved two-child
  // deletions + free-list node reuse, duplicates, dominated points, and late bulk eviction
  let adv : Array[Array[Double]] = []
  for i in 0..<120 {
    let d = i.to_double()
    adv.push([20.0 + d * 0.25, 280.0 - d * 0.8, 1.0 + d * 0.02])
  }
  for i in 0..<120 {
    let d = i.to_double()
    adv.push([19.8 - d * 0.12, 281.0 + d * 0.7, 4.0 + d * 0.02])
  }
  for i in 0..<60 {
    let slot = (i * 17 % 35).to_double()
    let z_band = (i / 3).to_double()
    adv.push([8.0 + slot * 1.1, 190.0 - slot * 1.1, 7.0 + z_band * 0.05])
  }
  for i in 0..<19 {
    let base = adv[i * 10]
    let shift = if i % 2 == 0 { 0.0 } else { 1.5 }
    adv.push([base[0] + shift, base[1] + shift, base[2] + 0.1])
  }
  adv.push([6.5, 160.0, 9.2])

  let r_adv = [400.0, 400.0, 400.0]
  let perms = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
  let hv_base = @pareto.hypervolume_3d(adv, r_adv)
  for p_idx in 1..<perms.length() {
    let perm = perms[p_idx]
    let rotated = adv.map(fn(v) { [v[perm[0]], v[perm[1]], v[perm[2]]] })
    let hv_rot = @pareto.hypervolume_3d(rotated, r_adv)
    assert_true((hv_rot - hv_base).abs() <= 1.0e-7 * (1.0 + hv_base))
  }

  // Large-front O(N log N) scaling check on 2,016 mutually non-dominated DTLZ2 spherical points
  let fine_sphere = @pareto.dtlz2_front(3, 62)
  assert_eq(fine_sphere.length(), 2016)
  let hv_2016 = @pareto.hypervolume_3d(fine_sphere, [1.0, 1.0, 1.0])
  let continuum = 1.0 - 3.14159265358979323846 / 6.0
  assert_true(hv_2016 < continuum && continuum - hv_2016 < 0.015)
}

///|
test "3D AVL staircase signed-zero (-0.0/+0.0), negative coordinates and tiny-gap consistency" {
  // Mixed directions negate 0.0 -> -0.0 and -0.0 -> +0.0 on shared x=0 and z=0 planes
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Maximize]
  let neg_zero = -0.0
  let zero_pts = [
    [0.0, 4.0, 0.0], // norm: [-0.0, 4.0, -0.0]
    [neg_zero, 4.0, neg_zero], // norm: [+0.0, 4.0, +0.0] -> exact signed-zero duplicate
    [neg_zero, 2.0, -1.5], // norm: [+0.0, 2.0, 1.5] -> evicts (-0.0, 4.0) at higher z
    [2.5, 0.0, 0.0], // norm: [-2.5, 0.0, -0.0]
    [2.5, -1.5, -2.0], // norm: [-2.5, -1.5, 2.0] -> same x=-2.5 progressive y reduction
    [-3.0, 5.0, 2.0], // norm: [3.0, 5.0, -2.0]
    [4.0, -3.0, -4.0], // norm: [-4.0, -3.0, 4.0] -> late bulk dominator across negative/zero coords
  ]
  let zero_ref = [-5.0, 6.0, -5.0]
  let hv_zero_3d = @pareto.hypervolume_3d(zero_pts, zero_ref, directions=dirs)
  let hv_zero_ie = @pareto.hypervolume_inclusion_exclusion(
    zero_pts,
    zero_ref,
    directions=dirs,
  )
  assert_true((hv_zero_3d - hv_zero_ie).abs() < 1.0e-10)

  // Purely negative coordinates with near-machine-precision z separation
  let neg_pts = [
    [-9.0, -3.0, -8.0],
    [-6.0, -7.0, -8.0 + 1.0e-12],
    [-6.0, -8.5, -5.0],
    [-4.0, -9.5, -9.0],
    [-7.5, -7.5, -4.0],
  ]
  let neg_ref = [-1.0, -1.0, -1.0]
  let hv_neg_3d = @pareto.hypervolume_3d(neg_pts, neg_ref)
  let hv_neg_ie = @pareto.hypervolume_inclusion_exclusion(neg_pts, neg_ref)
  assert_true((hv_neg_3d - hv_neg_ie).abs() < 1.0e-10)

  // Macro-scale (1e100 coordinates -> 3.23e302 volume near Double max) finite precision check
  let s = 1.0e100
  let macro_pts = [
    [2.0 * s, 6.0 * s, 4.0 * s],
    [5.0 * s, 2.0 * s, 6.0 * s],
    [7.0 * s, 5.0 * s, 1.0 * s],
  ]
  let macro_ref = [10.0 * s, 10.0 * s, 10.0 * s]
  let hv_macro = @pareto.hypervolume_3d(macro_pts, macro_ref)
  let hv_macro_ie = @pareto.hypervolume_inclusion_exclusion(
    macro_pts, macro_ref,
  )
  assert_false(hv_macro.is_inf() || hv_macro.is_nan())
  assert_true((hv_macro - 3.23e302).abs() <= 1.0e-11 * 3.23e302)
  assert_true((hv_macro - hv_macro_ie).abs() <= 1.0e-11 * hv_macro_ie)
}
