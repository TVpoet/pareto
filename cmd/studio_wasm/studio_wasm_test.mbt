///|
fn str_contains(haystack : String, needle : String) -> Bool {
  let h : Array[Char] = []
  let n : Array[Char] = []
  for c in haystack {
    h.push(c)
  }
  for c in needle {
    n.push(c)
  }
  if n.is_empty() {
    return true
  }
  if n.length() > h.length() {
    return false
  }
  let limit = h.length() - n.length()
  for i in 0..<=limit {
    let mut ok = true
    for j in 0..<n.length() {
      if h[i + j] != n[j] {
        ok = false
        break
      }
    }
    if ok {
      return true
    }
  }
  false
}

///|
fn is_balanced_json_object(s : String) -> Bool {
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  if chars.length() < 2 || chars[0] != '{' || chars[chars.length() - 1] != '}' {
    return false
  }
  let mut in_str = false
  let mut escaped = false
  let mut brace_depth = 0
  let mut bracket_depth = 0
  for i in 0..<chars.length() {
    let c = chars[i]
    if in_str {
      if escaped {
        escaped = false
      } else if c == '\\' {
        escaped = true
      } else if c == '"' {
        in_str = false
      }
    } else if c == '"' {
      in_str = true
    } else if c == '{' {
      brace_depth = brace_depth + 1
    } else if c == '}' {
      brace_depth = brace_depth - 1
      if brace_depth < 0 {
        return false
      }
    } else if c == '[' {
      bracket_depth = bracket_depth + 1
    } else if c == ']' {
      bracket_depth = bracket_depth - 1
      if bracket_depth < 0 {
        return false
      }
    }
  }
  !in_str && brace_depth == 0 && bracket_depth == 0
}

///|
test "run_benchmark executes all solvers across 2D and 3D problems with valid JSON" {
  let cases = [
    ("zdt1", "nsga2", 16, 8, 2026),
    ("zdt2", "moead_tch", 16, 8, 2026),
    ("zdt3", "moead_pbi", 16, 8, 2026),
    ("tpms_3d", "smsemoa", 15, 6, 2026),
    ("dtlz2_3d", "nsga2", 15, 6, 2026),
  ]
  for i in 0..<cases.length() {
    let (prob, solver, pop, gens, seed) = cases[i]
    let out = @studio_wasm.run_benchmark(prob, solver, pop, gens, seed)
    assert_true(is_balanced_json_object(out))
    assert_false(str_contains(out, "\"error\""))
    assert_true(str_contains(out, "\"problem\":\"\{prob}\""))
    assert_true(str_contains(out, "\"solver\":\"\{solver}\""))
    assert_true(str_contains(out, "\"directions\":"))
    assert_true(str_contains(out, "\"axis_labels\":"))
    assert_true(str_contains(out, "\"front\":"))
    assert_true(str_contains(out, "\"reference_front\":"))
    assert_true(str_contains(out, "\"hv\":"))
    assert_true(str_contains(out, "\"hv_history\":"))
    assert_true(str_contains(out, "\"igd_plus\":"))
    assert_true(str_contains(out, "\"gd_plus\":"))
    assert_true(str_contains(out, "\"r2\":"))
    assert_true(str_contains(out, "\"spacing\":"))
    assert_true(str_contains(out, "\"knee_index\":"))
    assert_true(str_contains(out, "\"topsis_index\":"))
    assert_true(str_contains(out, "\"evaluations\":"))
  }
}

///|
test "run_benchmark returns structured JSON errors on invalid inputs" {
  let bad_prob = @studio_wasm.run_benchmark("unknown", "nsga2", 16, 5, 1)
  assert_true(is_balanced_json_object(bad_prob))
  assert_true(str_contains(bad_prob, "\"error\":"))

  let bad_solver = @studio_wasm.run_benchmark("zdt1", "invalid", 16, 5, 1)
  assert_true(is_balanced_json_object(bad_solver))
  assert_true(str_contains(bad_solver, "\"error\":"))

  let bad_pop = @studio_wasm.run_benchmark("zdt1", "nsga2", 2, 5, 1)
  assert_true(is_balanced_json_object(bad_pop))
  assert_true(str_contains(bad_pop, "\"error\":"))
}

///|
test "evaluate_custom_front handles 2D, 3D mixed-direction, and 4D CSV fronts" {
  // 3D mixed-direction CSV with header row and comment line
  let csv3 =
    #|# 3D TPMS Lattice sample
    #|Stiffness, Density, StressKt
    #|0.18, 0.28, 2.40
    #|0.24, 0.39, 2.15
    #|0.11, 0.20, 3.10
    #|0.14, 0.32, 3.40
    #|0.21, 0.33, 2.25
  let res3 = @studio_wasm.evaluate_custom_front(
    csv3, "max, min, min", "0.01, 0.55, 6.0",
  )
  assert_true(is_balanced_json_object(res3))
  assert_false(str_contains(res3, "\"error\""))
  assert_true(str_contains(res3, "\"dim\":3"))
  assert_true(str_contains(res3, "\"total_points\":5"))
  assert_true(str_contains(res3, "\"front_size\":4"))
  assert_true(str_contains(res3, "\"hv_contributions\":"))
  assert_true(str_contains(res3, "\"knee_index\":"))
  assert_true(str_contains(res3, "\"topsis_ranking\":"))

  // 4D WFG exact HV with whitespace separators and auto reference point
  let csv4 =
    #|10.2 2.4 14.5 2.1
    #|12.8 1.9 8.2 1.9
    #|9.1 2.9 22.0 2.4
    #|13.5 3.1 25.0 2.6
    #|11.0 2.1 11.4 2.0
  let res4 = @studio_wasm.evaluate_custom_front(csv4, "", "")
  assert_true(is_balanced_json_object(res4))
  assert_false(str_contains(res4, "\"error\""))
  assert_true(str_contains(res4, "\"dim\":4"))
  assert_true(str_contains(res4, "\"total_points\":5"))
  assert_true(str_contains(res4, "\"front_size\":4"))
  assert_true(str_contains(res4, "Exact 4D WFG"))

  // Invalid CSV produces error JSON rather than aborting
  let bad = @studio_wasm.evaluate_custom_front(
    "1.0, abc\n2.0, 3.0", "min,min", "",
  )
  assert_true(is_balanced_json_object(bad))
  assert_true(str_contains(bad, "\"error\":"))
}
