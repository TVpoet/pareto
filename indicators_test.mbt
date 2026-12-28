///|
test "zero-error self-consistency of GD, GD+, IGD, IGD+ and epsilon indicators" {
  let ref_front = [[1.0, 4.0], [2.0, 2.0], [4.0, 1.0]]
  assert_eq(@pareto.gd(ref_front, ref_front), 0.0)
  assert_eq(@pareto.gd_plus(ref_front, ref_front), 0.0)
  assert_eq(@pareto.igd(ref_front, ref_front), 0.0)
  assert_eq(@pareto.igd_plus(ref_front, ref_front), 0.0)
  assert_eq(@pareto.epsilon_additive(ref_front, ref_front), 0.0)
  assert_true(
    (@pareto.epsilon_multiplicative(ref_front, ref_front) - 1.0).abs() < 1.0e-12,
  )
}

///|
test "Ishibuchi counterexample: IGD+ preserves weak Pareto compliance where classical IGD fails" {
  // Coarse reference sample of true front
  let reference = [[0.0, 4.0], [4.0, 0.0]]
  // Approximation A strictly dominates approximation B ([0.0, 1.0] < [0.0, 3.5])
  let approx_a = [[0.0, 1.0]]
  let approx_b = [[0.0, 3.5]]
  assert_true(@pareto.dominates(approx_a[0], approx_b[0]))

  // Classical IGD wrongly ranks dominated B (2.9075) better than dominating A (3.5616)
  let igd_a = @pareto.igd(approx_a, reference)
  let igd_b = @pareto.igd(approx_b, reference)
  assert_true(igd_a > igd_b)

  // Weakly Pareto-compliant IGD+ rightly ranks A (0.50) strictly better than B (1.75)
  let igdp_a = @pareto.igd_plus(approx_a, reference)
  let igdp_b = @pareto.igd_plus(approx_b, reference)
  assert_true((igdp_a - 0.50).abs() < 1.0e-12)
  assert_true((igdp_b - 1.75).abs() < 1.0e-12)
  assert_true(igdp_a < igdp_b)
  assert_eq(@pareto.gd_plus(approx_a, reference), 0.0)
}

///|
test "additive and multiplicative epsilon indicators under mixed directions" {
  // Objective 0: Maximize, Objective 1: Minimize
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let reference = [[10.0, 2.0], [6.0, 1.0]]
  let approx = [[8.0, 2.5], [5.0, 1.2]]
  // Normalized reference: [[-10, 2], [-6, 1]], approx: [[-8, 2.5], [-5, 1.2]]
  // For r0=[-10, 2]: a0 diff=[2, 0.5]->2.0; a1 diff=[5, -0.8]->5.0 => min = 2.0
  // For r1=[-6, 1]:  a0 diff=[-2, 1.5]->1.5; a1 diff=[1, 0.2]->1.0 => min = 1.0
  // Max over ref = 2.0
  let eps_add = @pareto.epsilon_additive(approx, reference, directions=dirs)
  assert_true((eps_add - 2.0).abs() < 1.0e-12)

  // Multiplicative:
  // For r0=[10, 2]: a0 ratios=[10/8=1.25, 2.5/2=1.25]->1.25; a1 ratios=[10/5=2, 1.2/2=0.6]->2.0 => min = 1.25
  // For r1=[6, 1]:  a0 ratios=[6/8=0.75, 2.5/1=2.5]->2.5;   a1 ratios=[6/5=1.2, 1.2/1=1.2]->1.2  => min = 1.20
  // Max over ref = 1.25
  let eps_mul = @pareto.epsilon_multiplicative(
    approx,
    reference,
    directions=dirs,
  )
  assert_true((eps_mul - 1.25).abs() < 1.0e-12)
}

///|
test "spacing uniformity and maximum spread diagonal" {
  // 5 equidistant points on line x + y = 4: (0,4), (1,3), (2,2), (3,1), (4,0)
  // Every point has L1 nearest-neighbor distance = 2.0 -> Spacing == 0.0
  let uniform_front = [
    [0.0, 4.0],
    [1.0, 3.0],
    [2.0, 2.0],
    [3.0, 1.0],
    [4.0, 0.0],
  ]
  assert_true(@pareto.spacing(uniform_front) < 1.0e-12)
  // Bounding box is [0,4] x [0,4] -> diagonal = sqrt(16 + 16) = sqrt(32)
  assert_true(
    (@pareto.maximum_spread(uniform_front) - 32.0.sqrt()).abs() < 1.0e-12,
  )

  let clumped_front = [[0.0, 4.0], [0.1, 3.9], [2.0, 2.0], [4.0, 0.0]]
  assert_true(@pareto.spacing(clumped_front) > 0.5)
}

///|
test "spacing and maximum_spread optional directions support and dimension validation" {
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Maximize]
  let front3 = [[10.0, 1.0, 20.0], [14.0, 3.0, 15.0], [18.0, 5.0, 10.0]]
  // Equidistant in L1 (|4| + |2| + |5| = 11 for adjacent points) -> spacing == 0.0
  let sp_dir = @pareto.spacing(front3, directions=dirs)
  let sp_def = @pareto.spacing(front3)
  assert_true(sp_dir < 1.0e-12)
  assert_true((sp_dir - sp_def).abs() < 1.0e-12)

  // Spans: [8, 4, 10] -> diagonal = sqrt(64 + 16 + 100) = sqrt(180)
  let ms_dir = @pareto.maximum_spread(front3, directions=dirs)
  assert_true((ms_dir - 180.0.sqrt()).abs() < 1.0e-12)
  assert_eq(@pareto.spacing([[5.0, 2.0, 9.0]], directions=dirs), 0.0)
  assert_eq(@pareto.maximum_spread([[5.0, 2.0, 9.0]], directions=dirs), 0.0)

  // Even on a single-point front, mismatched directions must raise DimensionMismatch
  let bad_sp : Result[Double, @pareto.ParetoError] = Ok(
    @pareto.spacing([[1.0, 2.0]], directions=dirs),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_sp, Err(@pareto.DimensionMismatch(expected=2, actual=3)))

  let bad_ms : Result[Double, @pareto.ParetoError] = Ok(
    @pareto.maximum_spread([[1.0, 2.0]], directions=[@pareto.Minimize]),
  ) catch {
    e => Err(e)
  }
  assert_eq(bad_ms, Err(@pareto.DimensionMismatch(expected=2, actual=1)))

  let empty_sp : Result[Double, @pareto.ParetoError] = Ok(
    @pareto.spacing([], directions=dirs),
  ) catch {
    e => Err(e)
  }
  assert_eq(empty_sp, Err(@pareto.EmptyFront))
}
