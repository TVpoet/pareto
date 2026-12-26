///|
test "strict and weak dominance under default minimization" {
  let a = [1.0, 2.0, 3.0]
  let b = [1.0, 2.5, 3.0]
  let c = [2.0, 1.5, 3.0]
  assert_eq(@pareto.compare_dominance(a, b), @pareto.Dominates)
  assert_eq(@pareto.compare_dominance(b, a), @pareto.DominatedBy)
  assert_eq(@pareto.compare_dominance(a, c), @pareto.NonDominated)
  assert_eq(@pareto.compare_dominance(a, [1.0, 2.0, 3.0]), @pareto.Equal)
  assert_true(@pareto.dominates(a, b))
  assert_false(@pareto.dominates(a, a))
  assert_true(@pareto.weakly_dominates(a, a))
  assert_true(@pareto.weakly_dominates(a, b))
  assert_false(@pareto.weakly_dominates(a, c))
}

///|
test "mixed maximize and minimize directions" {
  // Stiffness (Maximize), Mass (Minimize), Peak Stress (Minimize)
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let design_a = [120.0, 0.32, 45.0]
  let design_b = [110.0, 0.35, 45.0]
  let design_c = [130.0, 0.38, 42.0]
  assert_true(@pareto.dominates(design_a, design_b, directions=dirs))
  assert_false(@pareto.dominates(design_b, design_a, directions=dirs))
  assert_eq(
    @pareto.compare_dominance(design_a, design_c, directions=dirs),
    @pareto.NonDominated,
  )
  let norm_mat = @pareto.normalize_matrix([design_a, design_b], directions=dirs)
  assert_eq(norm_mat, [[-120.0, 0.32, 45.0], [-110.0, 0.35, 45.0]])
}

///|
test "additive epsilon dominance and epsilon box grid indexing" {
  let a = [1.04, 2.03]
  let b = [1.0, 2.0]
  assert_false(@pareto.dominates(a, b))
  assert_true(@pareto.epsilon_dominates(a, b, [0.05, 0.05]))
  assert_false(@pareto.epsilon_dominates(a, b, [0.02, 0.05]))
  let box_pos = @pareto.epsilon_box_index([0.29, 0.50], [0.1, 0.25])
  assert_eq(box_pos, [2, 2])
  let box_neg = @pareto.epsilon_box_index([0.25], [0.1], directions=[
    @pareto.Maximize,
  ])
  assert_eq(box_neg, [-3])
}

///|
test "candidate validation, direction helpers and lexicographic ordering" {
  let cand = @pareto.Candidate::new([0.5, 1.5], "gyroid_v1")
  assert_eq(cand.payload, "gyroid_v1")
  assert_eq(cand.objectives, [0.5, 1.5])
  assert_eq(@pareto.all_minimize(2), [@pareto.Minimize, @pareto.Minimize])
  assert_eq(@pareto.all_maximize(2), [@pareto.Maximize, @pareto.Maximize])
  assert_eq(@pareto.lexicographic_compare([1.0, 2.0], [1.0, 3.0]), -1)
  assert_eq(@pareto.lexicographic_compare([1.0, 3.0], [1.0, 2.0]), 1)
  assert_eq(@pareto.lexicographic_compare([1.0, 2.0], [1.0, 2.0]), 0)
}

///|
test "error handling for dimension mismatch, empty vectors and non-finite inputs" {
  let res_dim : Result[Bool, @pareto.ParetoError] = Ok(
    @pareto.dominates([1.0, 2.0], [1.0]),
  ) catch {
    e => Err(e)
  }
  assert_eq(res_dim, Err(@pareto.DimensionMismatch(expected=2, actual=1)))
  let res_empty : Result[Bool, @pareto.ParetoError] = Ok(
    @pareto.dominates([], []),
  ) catch {
    e => Err(e)
  }
  assert_eq(res_empty, Err(@pareto.EmptyObjectives))
  let nan_val = 0.0 / 0.0
  let res_nan : Result[Unit, @pareto.ParetoError] = Ok(
    @pareto.validate_point([1.0, nan_val]),
  ) catch {
    e => Err(e)
  }
  assert_true(res_nan is Err(@pareto.InvalidParameter(_)))
}
