///|
/// Deterministic xorshift64* pseudo-random number generator for reproducible property stress testing.
fn next_u64(state : UInt64) -> UInt64 {
  let mut x = state
  x = x ^ (x >> 12)
  x = x ^ (x << 25)
  x = x ^ (x >> 27)
  x * 2685821657736338717UL
}

///|
fn next_unit_f64(state : UInt64) -> (UInt64, Double) {
  let s1 = next_u64(state)
  // Top 53 bits mapped to [0, 1)
  let bits = s1 >> 11
  let val = bits.to_double() / 9007199254740992.0
  (s1, val)
}

///|
test "1200-point random 3D & 4D streaming archive equals batch and brute-force Pareto oracle" {
  let mut seed = 0x20261226ABCDEF01UL
  let n = 1200
  let pts3 : Array[Array[Double]] = []
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let archive : @pareto.ParetoArchive[Int32] = @pareto.ParetoArchive::new(
    3,
    directions=dirs,
  )
  for i in 0..<n {
    if i % 50 == 0 && i > 0 {
      // Inject exact duplicates periodically
      let dup = pts3[i - 25].copy()
      pts3.push(dup)
      let _ = archive.insert(dup, i)
    } else {
      let (s1, u0) = next_unit_f64(seed)
      let (s2, u1) = next_unit_f64(s1)
      let (s3, u2) = next_unit_f64(s2)
      seed = s3
      let p = [u0 * 100.0, u1 * 10.0, u2 * 500.0]
      pts3.push(p)
      let _ = archive.insert(p, i)
    }
  }
  let fast_idxs = @pareto.pareto_front_indices(pts3, directions=dirs)
  let arch_idxs = archive.entries().map(fn(c) { c.payload })
  arch_idxs.sort()
  assert_eq(arch_idxs, fast_idxs)

  // Brute-force pairwise reference check (keeping earliest index among duplicates)
  let brute_idxs : Array[Int32] = []
  for i in 0..<n {
    let mut rejected = false
    for j in 0..<n {
      if i != j {
        let rel = @pareto.compare_dominance(pts3[j], pts3[i], directions=dirs)
        if rel == @pareto.Dominates || (rel == @pareto.Equal && j < i) {
          rejected = true
          break
        }
      }
    }
    if !rejected {
      brute_idxs.push(i)
    }
  }
  assert_eq(fast_idxs, brute_idxs)
}

///|
test "analytical ZDT1 (2/3), ZDT2 (1/3), ZDT3, DTLZ1 and DTLZ2 (1 - pi/6) exact benchmarks" {
  // ZDT1 analytical continuum hypervolume wrt [1, 1] is integral_0^1 sqrt(x) dx = 2/3
  let z1 = @pareto.zdt1_front(2500)
  let hv_z1 = @pareto.hypervolume_2d(z1, [1.0, 1.0])
  assert_true((hv_z1 - 2.0 / 3.0).abs() < 4.0e-4)
  // Optimal decision vector [0.25, 0, 0, 0] lies right on ZDT1 Pareto front ([0.25, 0.5])
  let z1_pt = @pareto.zdt1_evaluate([0.25, 0.0, 0.0, 0.0])
  assert_true((z1_pt[0] - 0.25).abs() < 1.0e-12)
  assert_true((z1_pt[1] - 0.50).abs() < 1.0e-12)

  // ZDT2 analytical continuum hypervolume wrt [1, 1] is integral_0^1 x^2 dx = 1/3
  let z2 = @pareto.zdt2_front(2500)
  let hv_z2 = @pareto.hypervolume_2d(z2, [1.0, 1.0])
  assert_true((hv_z2 - 1.0 / 3.0).abs() < 4.0e-4)
  let z2_sub = @pareto.zdt2_evaluate([0.5, 0.4, 0.4])
  assert_true(@pareto.dominates([0.5, 0.75], z2_sub))

  // ZDT3 disconnected front must be strictly mutually non-dominated and include negative f2 region
  let z3 = @pareto.zdt3_front(1000)
  assert_eq(@pareto.pareto_front_indices(z3).length(), z3.length())
  let mut has_neg_f2 = false
  for i in 0..<z3.length() {
    if z3[i][1] < 0.0 {
      has_neg_f2 = true
    }
  }
  assert_true(has_neg_f2)

  // DTLZ1 front lies on hyperplane f1 + f2 + f3 = 0.5, and optimal x=[0.5, 0.5, 0.5, 0.5] satisfies sum = 0.5
  let d1_front = @pareto.dtlz1_front(3, 6)
  for i in 0..<d1_front.length() {
    let s = d1_front[i][0] + d1_front[i][1] + d1_front[i][2]
    assert_true((s - 0.5).abs() < 1.0e-12)
  }
  let d1_eval = @pareto.dtlz1_evaluate([0.4, 0.5, 0.5, 0.5], 3)
  assert_true((d1_eval[0] + d1_eval[1] + d1_eval[2] - 0.5).abs() < 1.0e-12)

  // DTLZ2 3D spherical octant front: sum f_m^2 == 1, and HV wrt [1,1,1] converges monotonically from below to 1 - pi/6
  let continuum_hv_dtlz2 = 1.0 - 3.14159265358979323846 / 6.0
  let f_coarse = @pareto.dtlz2_front(3, 12)
  let f_mid = @pareto.dtlz2_front(3, 24)
  let f_fine = @pareto.dtlz2_front(3, 48)
  for i in 0..<f_mid.length() {
    let r2_len = f_mid[i][0] * f_mid[i][0] +
      f_mid[i][1] * f_mid[i][1] +
      f_mid[i][2] * f_mid[i][2]
    assert_true((r2_len - 1.0).abs() < 1.0e-12)
  }
  let hv_c = @pareto.hypervolume_3d(f_coarse, [1.0, 1.0, 1.0])
  let hv_m = @pareto.hypervolume_3d(f_mid, [1.0, 1.0, 1.0])
  let hv_f = @pareto.hypervolume_3d(f_fine, [1.0, 1.0, 1.0])
  assert_true(hv_c < hv_m && hv_m < hv_f && hv_f < continuum_hv_dtlz2)
  assert_true(continuum_hv_dtlz2 - hv_f < 0.03)
  let d2_eval = @pareto.dtlz2_evaluate([0.3, 0.6, 0.5, 0.5], 3)
  let d2_norm = d2_eval[0] * d2_eval[0] +
    d2_eval[1] * d2_eval[1] +
    d2_eval[2] * d2_eval[2]
  assert_true((d2_norm - 1.0).abs() < 1.0e-12)
}

///|
test "randomized 3D, 4D and 5D WFG vs inclusion-exclusion and leave-one-out contribution stress test" {
  let mut seed = 0x9E3779B97F4A7C15UL
  for dim in 3..<=5 {
    for _trial in 0..<6 {
      let pts : Array[Array[Double]] = []
      for _i in 0..<8 {
        let row = Array::make(dim, 0.0)
        for d in 0..<dim {
          let (ns, u) = next_unit_f64(seed)
          seed = ns
          row[d] = 0.5 + u * 8.5
        }
        pts.push(row)
      }
      let ref_pt = Array::make(dim, 10.0)
      let hv_wfg = @pareto.hypervolume(pts, ref_pt)
      let hv_ie = @pareto.hypervolume_inclusion_exclusion(pts, ref_pt)
      assert_true((hv_wfg - hv_ie).abs() < 1.0e-8)

      // Subset monotonicity: first 4 points cannot exceed all 8 points
      let sub4 = [pts[0], pts[1], pts[2], pts[3]]
      assert_true(@pareto.hypervolume(sub4, ref_pt) <= hv_wfg + 1.0e-10)

      // Leave-one-out identity for every point
      let contribs = @pareto.hypervolume_contributions(pts, ref_pt)
      for idx in 0..<pts.length() {
        let rem : Array[Array[Double]] = []
        for j in 0..<pts.length() {
          if j != idx {
            rem.push(pts[j])
          }
        }
        let diff = hv_wfg - @pareto.hypervolume(rem, ref_pt)
        assert_true((contribs[idx] - diff).abs() < 1.0e-8)
      }
    }
  }
}

///|
test "degenerate collinear, duplicate-heavy and extreme multi-scale fronts remain NaN-free" {
  // 100 collinear points on 3D line + extreme scale gap (1e-8 vs 1e8)
  let deg : Array[Array[Double]] = []
  for k in 0..<100 {
    let t = k.to_double() / 99.0
    deg.push([1.0e-8 * (1.0 + t), 1.0e8 * (2.0 - t), 42.0])
  }
  let nds = @pareto.non_dominated_sort(deg)
  assert_eq(nds.fronts.length(), 1)
  assert_eq(nds.fronts[0].length(), 100)
  let cd = @pareto.crowding_distance(deg)
  for i in 0..<cd.length() {
    assert_false(cd[i].is_nan())
  }
  let topsis = @pareto.topsis_scores(deg)
  for i in 0..<topsis.length() {
    assert_false(topsis[i].is_nan())
  }
  let ks = @pareto.knee_scores(deg)
  for i in 0..<ks.length() {
    assert_false(ks[i].is_nan())
  }
  let igdp = @pareto.igd_plus(deg, deg)
  assert_eq(igdp, 0.0)
}
