///|
/// Example 2: 4D EV Battery Cold-Plate Microchannel Optimization & Solver Benchmarking
/// All 4 objectives are minimized:
///   0. Peak temperature rise dT_max [K]
///   1. Cell temperature spread sigma_T [K]
///   2. Coolant pumping power P_pump [W]
///   3. Cold-plate structural mass m_plate [kg]
fn evaluate_coldplate(
  width_mm : Double,
  fin_density : Double,
  vel_ms : Double,
) -> Array[Double] {
  let h_conv = 420.0 * vel_ms.sqrt() * fin_density / width_mm.sqrt()
  let dt_max = 18.5 / (0.35 + h_conv / 900.0) + 1.4
  let sigma_t = 6.2 / (0.4 + vel_ms * fin_density) + 0.18 * width_mm
  let p_pump = 2.8 *
    vel_ms *
    vel_ms *
    vel_ms *
    fin_density *
    fin_density /
    (width_mm * width_mm)
  let mass_kg = 1.65 + 0.42 * fin_density - 0.09 * width_mm
  [dt_max, sigma_t, p_pump, mass_kg]
}

///|
fn main {
  try {
    let eps = [0.4, 0.15, 1.5, 0.08]
    let eps_arch_a : @pareto.EpsilonArchive[String] = @pareto.EpsilonArchive::new(
      eps,
    )
    let eps_arch_b : @pareto.EpsilonArchive[String] = @pareto.EpsilonArchive::new(
      eps,
    )
    let ref_pool : Array[Array[Double]] = []

    // Solver A: fine balanced grid across microchannel design space
    for w_i in 0..<6 {
      let w = 1.8 + w_i.to_double() * 0.45
      for f_i in 0..<5 {
        let f = 1.0 + f_i.to_double() * 0.35
        for v_i in 0..<5 {
          let v = 0.35 + v_i.to_double() * 0.28
          let obj = evaluate_coldplate(w, f, v)
          ref_pool.push(obj)
          let _ = eps_arch_a.insert(obj, "A(w=\{w},f=\{f},v=\{v})")
        }
      }
    }

    // Solver B: coarse high-velocity biased exploration
    for w_i in 0..<4 {
      let w = 2.0 + w_i.to_double() * 0.7
      for f_i in 0..<4 {
        let f = 1.1 + f_i.to_double() * 0.45
        for v_i in 0..<4 {
          let v = 0.75 + v_i.to_double() * 0.30
          let obj = evaluate_coldplate(w, f, v)
          ref_pool.push(obj)
          let _ = eps_arch_b.insert(obj, "B(w=\{w},f=\{f},v=\{v})")
        }
      }
    }

    let true_ref = @pareto.pareto_front(ref_pool)
    let front_a = eps_arch_a.objectives_matrix()
    let front_b = eps_arch_b.objectives_matrix()
    let hv_ref = [18.0, 6.0, 45.0, 3.5]
    let hv4_a = @pareto.hypervolume(front_a, hv_ref)
    let hv4_b = @pareto.hypervolume(front_b, hv_ref)
    let igdp_a = @pareto.igd_plus(front_a, true_ref)
    let igdp_b = @pareto.igd_plus(front_b, true_ref)
    let eps_a = @pareto.epsilon_additive(front_a, true_ref)
    let eps_b = @pareto.epsilon_additive(front_b, true_ref)
    let weights4 = @pareto.simplex_lattice_weights(4, 4)
    let ideal4 = [2.0, 0.5, 0.05, 1.5]
    let r2_a = @pareto.r2_indicator(front_a, weights4, ideal4)
    let r2_b = @pareto.r2_indicator(front_b, weights4, ideal4)

    println(
      "=== Example 2: 4D Battery Cold-Plate Epsilon Archive & Benchmarking ===",
    )
    println("Combined reference Pareto front size: \{true_ref.length()}")
    println(
      "Solver A: \{eps_arch_a.total_evaluated()} evals -> \{eps_arch_a.len()} epsilon-boxes | 4D WFG HV = \{hv4_a} | IGD+ = \{igdp_a} | Eps+ = \{eps_a} | R2 = \{r2_a}",
    )
    println(
      "Solver B: \{eps_arch_b.total_evaluated()} evals -> \{eps_arch_b.len()} epsilon-boxes | 4D WFG HV = \{hv4_b} | IGD+ = \{igdp_b} | Eps+ = \{eps_b} | R2 = \{r2_b}",
    )
  } catch {
    err => println("Unexpected error: \{err}")
  }
}
