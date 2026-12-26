///|
test "Das-Dennis simplex lattice weights cardinality and partition-of-unity" {
  let w2 = @pareto.simplex_lattice_weights(2, 4)
  assert_eq(w2.length(), 5)
  let w3 = @pareto.simplex_lattice_weights(3, 4)
  // C(4 + 3 - 1, 3 - 1) = C(6, 2) = 15
  assert_eq(w3.length(), 15)
  let w4 = @pareto.simplex_lattice_weights(4, 3)
  // C(3 + 4 - 1, 4 - 1) = C(6, 3) = 20
  assert_eq(w4.length(), 20)
  for i in 0..<w4.length() {
    let mut sum = 0.0
    for j in 0..<4 {
      assert_true(w4[i][j] >= 0.0)
      sum = sum + w4[i][j]
    }
    assert_true((sum - 1.0).abs() < 1.0e-12)
  }
  assert_eq(@pareto.simplex_lattice_weights(3, 0), [
    [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0],
  ])
}

///|
test "R2 utility indicator monotonicity under dominance and front enrichment" {
  let weights = @pareto.simplex_lattice_weights(3, 5)
  let ideal = [0.0, 0.0, 0.0]
  let front_good = [[0.2, 0.5, 0.5], [0.5, 0.2, 0.5], [0.5, 0.5, 0.2]]
  let front_worse = [[0.4, 0.7, 0.7], [0.7, 0.4, 0.7], [0.7, 0.7, 0.4]]
  let r2_good = @pareto.r2_indicator(front_good, weights, ideal)
  let r2_worse = @pareto.r2_indicator(front_worse, weights, ideal)
  assert_true(r2_good < r2_worse)

  // Adding a genuinely improving center solution strictly decreases R2
  let front_enriched = [
    [0.2, 0.5, 0.5],
    [0.5, 0.2, 0.5],
    [0.5, 0.5, 0.2],
    [0.3, 0.3, 0.3],
  ]
  let r2_enriched = @pareto.r2_indicator(front_enriched, weights, ideal)
  assert_true(r2_enriched < r2_good)
}

///|
test "2D Empirical Attainment Function exact quantile corners and boundary attainment probabilities" {
  let runs = [
    [[1.0, 5.0], [3.0, 2.0]], // Run 0
    [[2.0, 4.0], [4.0, 1.0]], // Run 1
    [[1.5, 4.5], [2.5, 2.5]], // Run 2
  ]
  // Median attainment (50% -> >= 2 of 3 runs)
  let median_front = @pareto.eaf_2d_quantile(runs, 50.0)
  // Verify every corner on median_front has empirical attainment >= 2/3,
  // while nudging slightly toward utopia drops attainment strictly below 2/3!
  let probs_on = @pareto.eaf_2d_evaluate(runs, median_front)
  for i in 0..<probs_on.length() {
    assert_true(probs_on[i] >= 2.0 / 3.0 - 1.0e-12)
    let nudged = [[median_front[i][0] - 1.0e-4, median_front[i][1] - 1.0e-4]]
    let prob_nudged = @pareto.eaf_2d_evaluate(runs, nudged)[0]
    assert_true(prob_nudged < 2.0 / 3.0 - 1.0e-12)
  }

  // Worst attainment under mixed [Maximize, Minimize] for 2 runs
  let dirs = [@pareto.Maximize, @pareto.Minimize]
  let mixed_runs = [[[10.0, 2.0]], [[8.0, 1.0]]]
  let worst = @pareto.eaf_2d_quantile(mixed_runs, 100.0, directions=dirs)
  assert_eq(worst, [[8.0, 2.0]])
  assert_eq(
    @pareto.eaf_2d_evaluate(mixed_runs, [[8.0, 2.0]], directions=dirs),
    [1.0],
  )
}
