///|
test "2D and 3D knee-point detection locates exact maximum convex bulge design" {
  // Strongly kinked 2D engineering front: sharp knee at index 2 ([0.18, 0.20])
  let front2d = [
    [0.0, 1.0],
    [0.10, 0.55],
    [0.18, 0.20], // knee: small sacrifice in f1 yields massive drop in f2; beyond here f2 barely improves
    [0.60, 0.12],
    [1.0, 0.0],
  ]
  assert_eq(@pareto.knee_point_index(front2d), 2)
  let scores2 = @pareto.knee_scores(front2d)
  // Extreme anchors have zero hyperplane distance
  assert_true(scores2[0].abs() < 1.0e-12)
  assert_true(scores2[4].abs() < 1.0e-12)
  assert_true(scores2[2] > scores2[1] && scores2[2] > scores2[3])

  // 3D mixed-direction structural front: [Maximize Stiffness (GPa), Minimize Mass (kg), Minimize Peak Stress (MPa)]
  let dirs3 = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let front3d = [
    [200.0, 1.00, 180.0], // 0: max stiffness extreme
    [100.0, 0.20, 260.0], // 1: min mass extreme
    [120.0, 0.85, 80.0], // 2: min stress extreme
    [182.0, 0.34, 105.0], // 3: balanced high-stiffness low-mass low-stress knee design!
    [150.0, 0.55, 165.0], // 4: mild trade-off
  ]
  assert_eq(@pareto.knee_point_index(front3d, directions=dirs3), 3)
}

///|
test "TOPSIS scale invariance, Utopia-Nadir compromise and ASF aspiration targeting" {
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let front = [
    [100.0, 10.0], // 0: high performance, high cost
    [92.0, 3.5], // 1: balanced compromise
    [50.0, 2.0], // 2: low performance, minimum cost
  ]
  assert_eq(@pareto.topsis_best(front, directions=dirs), 1)
  assert_eq(@pareto.utopia_nadir_compromise(front, directions=dirs), 1)

  // Rescaling cost from dollars to cents (x100) must leave TOPSIS scores and ranking invariant
  let front_rescaled = front.map(fn(p) { [p[0], p[1] * 100.0] })
  let s1 = @pareto.topsis_scores(front, directions=dirs)
  let s2 = @pareto.topsis_scores(front_rescaled, directions=dirs)
  for i in 0..<s1.length() {
    assert_true((s1[i] - s2[i]).abs() < 1.0e-12)
  }

  // ASF targeting strict low-cost aspiration [55.0, 2.05] with heavy cost weight selects index 2
  let pick_low_cost = @pareto.asf_select(
    front,
    [55.0, 2.05],
    weights=[0.1, 0.9],
    directions=dirs,
  )
  assert_eq(pick_low_cost, 2)
}
