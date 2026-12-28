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

///|
test "multi-layer HV pruning breaks zero-contribution ties by worst-front crowding and directions" {
  // Mixed directions: Maximize f0, Minimize f1, wrt ref_point = [-10.0, 10.0]
  // Canonical minimization coordinates:
  //   0: [0.0, 9.8]  (Rank 0, positive HV contribution)
  //   1: [0.8, 1.5]  (Rank 0, strictly dominates all Rank-1 points 3, 4, 5)
  //   2: [9.8, 0.0]  (Rank 0, positive HV contribution)
  //   3: [1.0, 9.5]  (Rank 1 left extreme boundary, 0 HV contribution -> +Inf within Rank 1)
  //   4: [1.1, 9.4]  (Rank 1 crowded interior neighbor of 3, 0 HV contribution -> must be evicted!)
  //   5: [8.0, 2.0]  (Rank 1 right extreme boundary, 0 HV contribution -> +Inf within Rank 1)
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let cands = [
    @pareto.Candidate::new([0.0, 9.8], 0),
    @pareto.Candidate::new([-0.8, 1.5], 1),
    @pareto.Candidate::new([-9.8, 0.0], 2),
    @pareto.Candidate::new([-1.0, 9.5], 3),
    @pareto.Candidate::new([-1.1, 9.4], 4),
    @pareto.Candidate::new([-8.0, 2.0], 5),
  ]
  let kept = @pareto.prune_by_hypervolume(
    cands,
    5,
    [-10.0, 10.0],
    directions=dirs,
  )
  assert_eq(kept.map(fn(c) { c.payload }), [0, 1, 2, 3, 5])

  // 3D mixed-direction single-front (Rank 0) crowding pruning with tied Maximize best boundary (f0 = 100.0):
  // Index 0 ([100, 4, 6]) and index 1 ([100, 6, 4]) tie at Maximize best f0 = 100.0 while trading off f1 vs f2;
  // canonical minimization (-100.0) gives +Inf to earliest index 0, index 2 and 3 hold f1/f2 boundaries (+Inf),
  // so interior-f1/f2 tied candidate 1 (finite crowding distance 17/9) is evicted.
  let dirs3 = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let crowd_cands = [
    @pareto.Candidate::new([100.0, 4.0, 6.0], 0),
    @pareto.Candidate::new([100.0, 6.0, 4.0], 1),
    @pareto.Candidate::new([60.0, 1.0, 10.0], 2),
    @pareto.Candidate::new([40.0, 10.0, 1.0], 3),
  ]
  assert_eq(
    @pareto.non_dominated_sort(
      crowd_cands.map(fn(c) { c.objectives }),
      directions=dirs3,
    ).fronts,
    [[0, 1, 2, 3]],
  )
  let kept_crowd = @pareto.prune_by_crowding(crowd_cands, 3, directions=dirs3)
  assert_eq(kept_crowd.map(fn(c) { c.payload }), [0, 2, 3])

  // 3D Rank-0 permuted front with degenerate flat f2 = 5.0: crowding pruning must evict
  // interior point 2 ([3, 7, 5], finite cd = 2.0) rather than granting it +Inf on flat f2 and evicting endpoint 0!
  let flat_crowd_cands = [
    @pareto.Candidate::new([0.0, 10.0, 5.0], 0),
    @pareto.Candidate::new([10.0, 0.0, 5.0], 1),
    @pareto.Candidate::new([3.0, 7.0, 5.0], 2),
  ]
  assert_eq(
    @pareto.non_dominated_sort(flat_crowd_cands.map(fn(c) { c.objectives })).fronts,
    [[0, 1, 2]],
  )
  let kept_flat_crowd = @pareto.prune_by_crowding(flat_crowd_cands, 2)
  assert_eq(kept_flat_crowd.map(fn(c) { c.payload }), [0, 1])

  // Micro-scale (1e-6) 3D HV pruning must evict outside-reference 0.0 contributor (index 0, +Inf crowding)
  // rather than lumping strictly positive ~1e-17..1e-16 interior contributors into a zero-contribution tie.
  let micro_cands = [
    @pareto.Candidate::new([2.0e-5, 0.0, 0.0], 0),
    @pareto.Candidate::new([1.0e-6, 8.0e-6, 8.0e-6], 1),
    @pareto.Candidate::new([4.0e-6, 4.0e-6, 4.0e-6], 2),
    @pareto.Candidate::new([8.0e-6, 1.0e-6, 1.0e-6], 3),
  ]
  let kept_micro = @pareto.prune_by_hypervolume(micro_cands, 3, [
    1.0e-5, 1.0e-5, 1.0e-5,
  ])
  assert_eq(kept_micro.map(fn(c) { c.payload }), [1, 2, 3])

  // Macro-scale (1e100 coordinates -> ~1e301 3D contributions) exact leave-one-out consistency
  let s100 = 1.0e100
  let macro_pts3 = [
    [2.0 * s100, 6.0 * s100, 4.0 * s100],
    [5.0 * s100, 2.0 * s100, 6.0 * s100],
    [7.0 * s100, 5.0 * s100, 1.0 * s100],
  ]
  let macro_r3 = [10.0 * s100, 10.0 * s100, 10.0 * s100]
  let macro_c3 = @pareto.hypervolume_contributions(macro_pts3, macro_r3)
  let macro_full3 = @pareto.hypervolume_3d(macro_pts3, macro_r3)
  for i in 0..<macro_pts3.length() {
    assert_false(macro_c3[i].is_inf() || macro_c3[i].is_nan())
    let sub : Array[Array[Double]] = []
    for j in 0..<macro_pts3.length() {
      if i != j {
        sub.push(macro_pts3[j])
      }
    }
    let expected = macro_full3 - @pareto.hypervolume_3d(sub, macro_r3)
    assert_true((macro_c3[i] - expected).abs() <= 1.0e-11 * macro_full3)
  }

  // 4D mixed-direction HV pruning down to max_size = 1 with exact duplicates, dominated point,
  // reference-boundary contact point, and outside-reference point
  let dirs4 = [
    @pareto.Maximize,
    @pareto.Minimize,
    @pareto.Maximize,
    @pareto.Minimize,
  ]
  let ref4 = [0.0, 10.0, 0.0, 10.0]
  let cands4 = [
    @pareto.Candidate::new([0.0, 1.0, 9.0, 1.0], 0), // touches f0 ref boundary (0.0) -> 0 HV
    @pareto.Candidate::new([9.0, 12.0, 9.0, 1.0], 1), // outside f1 ref (12.0 > 10.0) -> 0 HV
    @pareto.Candidate::new([8.0, 2.0, 7.0, 3.0], 2), // inside ref: box = 8*8*7*7 = 3136 (dup A)
    @pareto.Candidate::new([8.0, 2.0, 7.0, 3.0], 3), // exact duplicate of 2 (dup B)
    @pareto.Candidate::new([5.0, 4.0, 5.0, 4.0], 4), // dominated by 2 & 3 -> 0 HV
    @pareto.Candidate::new([3.0, 1.0, 2.0, 8.0], 5), // inside ref: smaller box = 3*9*2*2 = 108
  ]
  let kept4_one = @pareto.prune_by_hypervolume(
    cands4,
    1,
    ref4,
    directions=dirs4,
  )
  assert_eq(kept4_one.length(), 1)
  assert_true(kept4_one[0].payload == 2 || kept4_one[0].payload == 3)
  let hv4_one = @pareto.hypervolume(
    [kept4_one[0].objectives],
    ref4,
    directions=dirs4,
  )
  assert_true((hv4_one - 3136.0).abs() < 1.0e-9)

  // Mismatched directions must raise DimensionMismatch even when candidates.length() <= max_size
  let bad_hv_prune : Result[
    Array[@pareto.Candidate[Int32]],
    @pareto.ParetoError,
  ] = Ok(
    @pareto.prune_by_hypervolume(
      [@pareto.Candidate::new([1.0, 2.0], 0)],
      5,
      [10.0, 10.0],
      directions=[@pareto.Minimize, @pareto.Maximize, @pareto.Minimize],
    ),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_hv_prune, Err(@pareto.DimensionMismatch(expected=2, actual=3)))

  let bad_crowd_prune : Result[
    Array[@pareto.Candidate[Int32]],
    @pareto.ParetoError,
  ] = Ok(
    @pareto.prune_by_crowding([@pareto.Candidate::new([1.0, 2.0], 0)], 5, directions=[
      @pareto.Minimize,
      @pareto.Maximize,
      @pareto.Minimize,
    ]),
  ) catch {
    e => Err(e)
  }
  assert_eq(
    bad_crowd_prune,
    Err(@pareto.DimensionMismatch(expected=2, actual=3)),
  )
}
