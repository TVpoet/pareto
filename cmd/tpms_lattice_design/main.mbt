///|
/// Example 1: 3D Multi-Objective Design of Porous TPMS Lattice Metamaterials
/// Objectives:
///   0. Effective Modulus Ratio E*/Es        (Maximize)
///   1. Relative Density / Mass Fraction rho (Minimize)
///   2. Peak von Mises Stress Factor Kt      (Minimize)
fn main {
  try {
    let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
    let archive : @pareto.ParetoArchive[String] = @pareto.ParetoArchive::new(
      3,
      directions=dirs,
      duplicate_tol=1.0e-5,
    )
    let topologies = [
      ("Gyroid", 0.52, 1.65, 1.72),
      ("Diamond", 0.61, 1.58, 1.84),
      ("Primitive", 0.44, 1.85, 1.58),
      ("I-WP", 0.68, 1.52, 2.02),
    ]
    for t_idx in 0..<topologies.length() {
      let (name, c_mod, exp_n, kt_base) = topologies[t_idx]
      for r_step in 0..<10 {
        let rho = 0.14 + r_step.to_double() * 0.032
        for g_step in 0..<3 {
          let grading = g_step.to_double() * 0.15
          // Gibson-Ashby scaling law with functional grading trade-off
          let e_eff = c_mod *
            rho.sqrt() *
            rho *
            (1.0 + 0.18 * grading) *
            (1.8 / exp_n)
          let kt = kt_base / (rho.sqrt() * (1.0 + 0.12 * grading)) +
            0.35 * grading * grading
          let label = "\{name}(rho=\{rho}, grad=\{grading})"
          let _ = archive.insert([e_eff, rho, kt], label)
        }
      }
    }
    let full_front = archive.objectives_matrix()
    let ref_point = [0.01, 0.55, 6.0]
    let hv_full = @pareto.hypervolume_3d(full_front, ref_point, directions=dirs)
    println("=== Example 1: 3D TPMS Lattice Multi-Objective Selection ===")
    println(
      "Evaluated designs: \{archive.total_evaluated()} -> Non-dominated front size: \{archive.len()}",
    )
    println("Exact 3D Fonseca-Paquete-Lopez Hypervolume: \{hv_full}")
    let ideal = archive.ideal_point()
    println(
      "Archive Ideal Point [E*/Es, rho, Kt]: [\{ideal[0]}, \{ideal[1]}, \{ideal[2]}]",
    )

    // Prune archive to 6 representative manufacturable candidates via SMS-EMOA HV contribution
    archive.prune_to_hypervolume(6, ref_point)
    let shortlist = archive.entries()
    let short_objs = archive.objectives_matrix()
    let knee_idx = @pareto.knee_point_index(short_objs, directions=dirs)
    let topsis_idx = @pareto.topsis_best(
      short_objs,
      weights=[0.45, 0.30, 0.25],
      directions=dirs,
    )
    let asf_idx = @pareto.asf_select(
      short_objs,
      [0.14, 0.25, 3.10],
      weights=[0.4, 0.3, 0.3],
      directions=dirs,
    )
    println("Shortlisted 6 designs after HV-contribution pruning:")
    for i in 0..<shortlist.length() {
      let c = shortlist[i]
      let o = c.objectives
      println(
        "  [\{i}] \{c.payload} -> [E*/Es=\{o[0]}, rho=\{o[1]}, Kt=\{o[2]}]",
      )
    }
    println(
      "Selected Maximum-Bulge Knee Design : [\{knee_idx}] \{shortlist[knee_idx].payload}",
    )
    println(
      "Selected Weighted TOPSIS Design    : [\{topsis_idx}] \{shortlist[topsis_idx].payload}",
    )
    println(
      "Selected Target-ASF Design         : [\{asf_idx}] \{shortlist[asf_idx].payload}",
    )
  } catch {
    err => println("Unexpected error: \{err}")
  }
}
