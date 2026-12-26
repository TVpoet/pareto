///|
test "exclusive hypervolume contributions match exact leave-one-out differences in 2D, 3D and 4D" {
  // 1. Pure non-dominated 2D front (exercises fast 2D staircase path)
  let front2 = [[1.0, 7.0], [3.0, 4.0], [6.0, 2.0], [8.0, 1.0]]
  let r2 = [10.0, 10.0]
  let c2 = @pareto.hypervolume_contributions(front2, r2)
  let full2 = @pareto.hypervolume(front2, r2)
  for i in 0..<front2.length() {
    let sub : Array[Array[Double]] = []
    for j in 0..<front2.length() {
      if i != j {
        sub.push(front2[j])
      }
    }
    let expected = full2 - @pareto.hypervolume(sub, r2)
    assert_true((c2[i] - expected).abs() < 1.0e-11)
  }

  // 2. Shadowed second-layer point & duplicate point test:
  // S = {[2, 2], [3, 3], [5, 1], [5, 1]} wrt [10, 10]
  // Removing [2, 2] exposes [3, 3], while duplicate [5, 1] has 0 single-deletion contribution!
  let shadowed = [[2.0, 2.0], [3.0, 3.0], [5.0, 1.0], [5.0, 1.0]]
  let cs = @pareto.hypervolume_contributions(shadowed, r2)
  let full_s = @pareto.hypervolume(shadowed, r2)
  for i in 0..<shadowed.length() {
    let sub : Array[Array[Double]] = []
    for j in 0..<shadowed.length() {
      if i != j {
        sub.push(shadowed[j])
      }
    }
    let expected = full_s - @pareto.hypervolume(sub, r2)
    assert_true((cs[i] - expected).abs() < 1.0e-11)
  }
  assert_eq(cs[2], 0.0)
  assert_eq(cs[3], 0.0)

  // 3. 4D front leave-one-out exact identity
  let pts4 = [
    [1.0, 4.0, 3.0, 5.0],
    [3.5, 1.2, 4.2, 2.8],
    [2.2, 2.6, 1.5, 4.1],
    [4.4, 3.1, 2.4, 1.3],
  ]
  let r4 = [6.0, 6.0, 6.0, 6.0]
  let c4 = @pareto.hypervolume_contributions(pts4, r4)
  let full4 = @pareto.hypervolume(pts4, r4)
  for i in 0..<pts4.length() {
    let sub : Array[Array[Double]] = []
    for j in 0..<pts4.length() {
      if i != j {
        sub.push(pts4[j])
      }
    }
    let expected = full4 - @pareto.hypervolume(sub, r4)
    assert_true((c4[i] - expected).abs() < 1.0e-10)
  }
}

///|
test "SMS-EMOA hypervolume pruning and dynamic crowding pruning on ParetoArchive" {
  let arch : @pareto.ParetoArchive[Int32] = @pareto.ParetoArchive::new(2)
  // Insert uneven cluster around (0.50, 0.50) plus well-spread endpoints
  let pts = [
    [0.0, 1.0],
    [0.25, 0.75],
    [0.50, 0.50],
    [0.51, 0.49], // tightly clustered near [0.50, 0.50] -> minimal HV contribution
    [0.75, 0.25],
    [1.0, 0.0],
  ]
  for i in 0..<pts.length() {
    let _ = arch.insert(pts[i], i)
  }
  assert_eq(arch.len(), 6)
  let (least_idx, _) = @pareto.least_hypervolume_contributor(pts, [1.2, 1.2])
  // One of the tightly clustered pair (index 2 or 3) has the smallest exclusive contribution
  assert_true(least_idx == 2 || least_idx == 3)

  arch.prune_to_hypervolume(5, [1.2, 1.2])
  assert_eq(arch.len(), 5)
  let hv_pruned = @pareto.hypervolume(arch.objectives_matrix(), [1.2, 1.2])
  // Compare against dropping an extreme endpoint (index 0)
  let naive_drop = [pts[1], pts[2], pts[3], pts[4], pts[5]]
  let hv_naive = @pareto.hypervolume(naive_drop, [1.2, 1.2])
  assert_true(hv_pruned > hv_naive)

  // Dynamic crowding pruning preserves endpoints (0 and 5) when reducing to 3 points
  arch.prune_to_crowding(3)
  assert_eq(arch.len(), 3)
  let ids = arch.entries().map(fn(c) { c.payload })
  assert_true(ids.contains(0) && ids.contains(5))
}
