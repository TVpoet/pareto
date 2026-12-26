///|
test "1D, 2D and 3D unified hypervolume matches inclusion-exclusion oracle" {
  assert_true(
    (@pareto.hypervolume([[3.0], [1.5], [4.0]], [5.0]) - 3.5).abs() < 1.0e-12,
  )
  let pts3 = [
    [1.2, 4.5, 6.1],
    [3.4, 1.8, 5.2],
    [5.0, 3.1, 2.4],
    [2.5, 2.9, 4.0],
    [4.2, 5.5, 1.1],
  ]
  let r3 = [8.0, 8.0, 8.0]
  let hv_sweep = @pareto.hypervolume(pts3, r3)
  let hv_ie = @pareto.hypervolume_inclusion_exclusion(pts3, r3)
  assert_true((hv_sweep - hv_ie).abs() < 1.0e-10)
}

///|
test "4D exact WFG hypervolume matches combinatorial inclusion-exclusion and permutation invariance" {
  let pts4 = [
    [1.0, 5.0, 4.0, 6.0],
    [4.0, 1.5, 5.5, 3.0],
    [2.5, 3.0, 1.2, 5.0],
    [5.2, 2.2, 3.3, 1.4],
    [3.0, 4.0, 2.8, 2.6],
    [1.8, 2.4, 4.8, 4.2],
    [3.0, 4.0, 2.8, 2.6], // duplicate
    [4.5, 4.5, 4.5, 4.5], // dominated by [3.0, 4.0, 2.8, 2.6]
  ]
  let r4 = [7.0, 7.0, 7.0, 7.0]
  let hv_wfg = @pareto.hypervolume(pts4, r4)
  let hv_ie = @pareto.hypervolume_inclusion_exclusion(pts4, r4)
  assert_true((hv_wfg - hv_ie).abs() < 1.0e-9)

  // Permute coordinates (3, 1, 0, 2) -> hypervolume must be strictly invariant
  let pts4_perm = pts4.map(fn(p) { [p[3], p[1], p[0], p[2]] })
  let hv_perm = @pareto.hypervolume(pts4_perm, r4)
  assert_true((hv_wfg - hv_perm).abs() < 1.0e-9)
}

///|
test "5D and 6D exact WFG hypervolume matches inclusion-exclusion and mixed directions" {
  let pts5 = [
    [1.0, 4.0, 3.0, 5.0, 2.0],
    [3.0, 1.0, 4.5, 2.5, 4.0],
    [2.0, 3.0, 1.5, 4.0, 3.5],
    [4.5, 2.0, 2.0, 1.2, 4.8],
    [2.8, 2.5, 3.2, 3.1, 1.0],
    [1.6, 3.8, 2.4, 2.2, 3.9],
  ]
  let r5 = [6.0, 6.0, 6.0, 6.0, 6.0]
  let hv5_wfg = @pareto.hypervolume(pts5, r5)
  let hv5_ie = @pareto.hypervolume_inclusion_exclusion(pts5, r5)
  assert_true((hv5_wfg - hv5_ie).abs() < 1.0e-8)

  let dirs6 = [
    @pareto.Maximize,
    @pareto.Minimize,
    @pareto.Maximize,
    @pareto.Minimize,
    @pareto.Minimize,
    @pareto.Maximize,
  ]
  let pts6 = [
    [5.0, 1.0, 4.0, 2.0, 3.0, 2.0],
    [3.0, 2.5, 5.5, 1.2, 2.0, 4.5],
    [4.2, 1.8, 3.0, 3.5, 1.1, 5.2],
    [2.5, 0.8, 4.8, 2.4, 4.0, 3.8],
  ]
  let r6 = [1.0, 5.0, 1.0, 5.0, 5.0, 1.0]
  let hv6_wfg = @pareto.hypervolume(pts6, r6, directions=dirs6)
  let hv6_ie = @pareto.hypervolume_inclusion_exclusion(
    pts6,
    r6,
    directions=dirs6,
  )
  assert_true((hv6_wfg - hv6_ie).abs() < 1.0e-8)
}
