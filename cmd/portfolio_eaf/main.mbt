///|
/// Example 3: Multi-Run Stochastic Portfolio Frontier & 2D Empirical Attainment Function (EAF)
/// Objectives:
///   0. Expected Annual Return [%] (Maximize)
///   1. 95% Tail CVaR Risk [%]     (Minimize)
fn main {
  try {
    let dirs = [@pareto.Maximize, @pareto.Minimize]
    let runs : Array[Array[Array[Double]]] = []
    for run_id in 0..<7 {
      let shift_ret = (run_id - 3).to_double() * 0.35
      let shift_risk = (run_id * 3 % 5).to_double() * 0.22
      let run_pts : Array[Array[Double]] = []
      for k in 0..<=12 {
        let w_equity = k.to_double() / 12.0
        let exp_return = 4.2 +
          11.5 * w_equity -
          1.8 * w_equity * w_equity +
          shift_ret
        let cvar_risk = 2.1 +
          14.0 * w_equity * w_equity +
          1.5 * w_equity +
          shift_risk
        run_pts.push([exp_return, cvar_risk])
      }
      runs.push(run_pts)
    }

    let best_surface = @pareto.eaf_2d_quantile(runs, 15.0, directions=dirs)
    let median_surface = @pareto.eaf_2d_quantile(runs, 50.0, directions=dirs)
    let worst_surface = @pareto.eaf_2d_quantile(runs, 100.0, directions=dirs)
    let median_probs = @pareto.eaf_2d_evaluate(
      runs,
      median_surface,
      directions=dirs,
    )
    let sp = @pareto.spacing(median_surface, directions=dirs)
    let comp_idx = @pareto.utopia_nadir_compromise(
      median_surface,
      weights=[0.55, 0.45],
      directions=dirs,
    )

    println(
      "=== Example 3: Stochastic Portfolio 2D Empirical Attainment Analysis ===",
    )
    println("Independent evolutionary runs analyzed : \{runs.length()}")
    println("Best (15%) attainment front corners    : \{best_surface.length()}")
    println(
      "Median (50%) attainment front corners  : \{median_surface.length()} (Spacing = \{sp})",
    )
    println(
      "Worst (100%) guaranteed front corners  : \{worst_surface.length()}",
    )
    println(
      "Median attainment probabilities check  : min = \{median_probs[0]}, count = \{median_probs.length()}",
    )
    let pick = median_surface[comp_idx]
    println(
      "Recommended median compromise portfolio: [Return %=\{pick[0]}, CVaR %=\{pick[1]}]",
    )
  } catch {
    err => println("Unexpected error: \{err}")
  }
}
