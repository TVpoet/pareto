///|
test "online ParetoArchive matches batch pareto_front_indices and tracks ideal/nadir" {
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let archive : @pareto.ParetoArchive[Int32] = @pareto.ParetoArchive::new(
    3,
    directions=dirs,
  )
  let stream = [
    [100.0, 0.40, 50.0], // 0
    [120.0, 0.35, 48.0], // 1 (dominates 0)
    [120.0, 0.35, 48.0], // 2 (exact duplicate of 1 -> rejected)
    [95.0, 0.25, 60.0], // 3 (non-dominated: lowest mass)
    [115.0, 0.38, 52.0], // 4 (dominated by 1)
    [140.0, 0.50, 42.0], // 5 (non-dominated: highest stiffness & lowest stress)
  ]
  for i in 0..<stream.length() {
    let _ = archive.insert(stream[i], i)
  }
  assert_eq(archive.total_evaluated(), 6)
  assert_eq(archive.len(), 3)
  let expected_idxs = @pareto.pareto_front_indices(stream, directions=dirs)
  assert_eq(expected_idxs, [1, 3, 5])
  let kept_ids = archive.entries().map(fn(c) { c.payload })
  assert_eq(kept_ids, [1, 3, 5])
  // Ideal: max stiffness = 140, min mass = 0.25, min stress = 42
  assert_eq(archive.ideal_point(), [140.0, 0.25, 42.0])
  // Nadir across archive: min stiffness = 95, max mass = 0.50, max stress = 60
  assert_eq(archive.nadir_point(), [95.0, 0.50, 60.0])
}

///|
test "ParetoArchive duplicate_tol suppresses numerical solver jitter" {
  let archive : @pareto.ParetoArchive[String] = @pareto.ParetoArchive::new(
    2,
    duplicate_tol=1.0e-4,
  )
  assert_true(archive.insert([1.0, 2.0], "base"))
  // Mutually non-dominated jitter within 1e-4 Chebyshev radius -> suppressed
  assert_false(archive.insert([1.00005, 1.99996], "jitter"))
  assert_eq(archive.len(), 1)
  // Distinct trade-off outside tolerance -> accepted
  assert_true(archive.insert([1.1, 1.8], "distinct"))
  assert_eq(archive.len(), 2)
}

///|
test "EpsilonArchive bounds dense front cardinality and refines intra-box corner proximity" {
  let eps_arch : @pareto.EpsilonArchive[Int32] = @pareto.EpsilonArchive::new([
    0.1, 0.1,
  ])
  // Sample 101 dense points along convex front f2 = (1 - f1)^2 for f1 in [0, 1]
  for k in 0..<=100 {
    let f1 = k.to_double() / 100.0
    let f2 = (1.0 - f1) * (1.0 - f1)
    let _ = eps_arch.insert([f1, f2], k)
  }
  assert_eq(eps_arch.total_evaluated(), 101)
  // Exact non-dominated 0.1x0.1 boxes along f2 = (1 - f1)^2:
  // (0.06, 0.8836)->[0,8], (0.17, 0.6889)->[1,6], (0.29, 0.5041)->[2,5],
  // (0.37, 0.3969)->[3,3], (0.46, 0.2916)->[4,2], (0.56, 0.1936)->[5,1], (0.69, 0.0961)->[6,0]
  assert_eq(eps_arch.len(), 7)
  assert_eq(eps_arch.boxes(), [
    [0, 8],
    [1, 6],
    [2, 5],
    [3, 3],
    [4, 2],
    [5, 1],
    [6, 0],
  ])

  // Verify intra-box replacement prefers point closer to ideal box corner
  let single_box : @pareto.EpsilonArchive[String] = @pareto.EpsilonArchive::new([
      1.0, 1.0,
    ],
  )
  // Both lie in box [0, 0]; [0.2, 0.7] (dist^2=0.53) vs [0.3, 0.4] (dist^2=0.25, mutually non-dominated)
  assert_true(single_box.insert([0.2, 0.7], "farther_from_corner"))
  assert_true(single_box.insert([0.3, 0.4], "closer_to_corner"))
  assert_eq(single_box.len(), 1)
  assert_eq(single_box.entries()[0].payload, "closer_to_corner")
  // Worse intra-box point is rejected
  assert_false(single_box.insert([0.8, 0.35], "worse_corner_dist"))
  assert_eq(single_box.entries()[0].payload, "closer_to_corner")

  // Guard against IEEE-754 decimal ULP drift (0.3 / 0.1 = 2.9999999999999996)
  assert_eq(@pareto.epsilon_box_index([0.3, 0.6, 0.7], [0.1, 0.1, 0.1]), [
    3, 6, 7,
  ])
}
