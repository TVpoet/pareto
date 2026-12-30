///|
fn int_to_u64(n : Int32) -> UInt64 {
  let mut v = if n < 0 { -(n + 1) } else { n }
  let mut acc = 0UL
  let mut bit = 1UL
  while v > 0 {
    if v % 2 != 0 {
      acc = acc + bit
    }
    v = v / 2
    bit = bit << 1
  }
  if acc == 0UL {
    0x20261230UL
  } else {
    acc
  }
}

///|
fn trim_ascii(s : String) -> String {
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi {
    let c = chars[lo]
    if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
      lo = lo + 1
    } else {
      break
    }
  }
  while hi > lo {
    let c = chars[hi - 1]
    if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
      hi = hi - 1
    } else {
      break
    }
  }
  let sb = StringBuilder()
  for i in lo..<hi {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn to_lower_ascii(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    let lc = match c {
      'A' => 'a'
      'B' => 'b'
      'C' => 'c'
      'D' => 'd'
      'E' => 'e'
      'F' => 'f'
      'G' => 'g'
      'H' => 'h'
      'I' => 'i'
      'J' => 'j'
      'K' => 'k'
      'L' => 'l'
      'M' => 'm'
      'N' => 'n'
      'O' => 'o'
      'P' => 'p'
      'Q' => 'q'
      'R' => 'r'
      'S' => 's'
      'T' => 't'
      'U' => 'u'
      'V' => 'v'
      'W' => 'w'
      'X' => 'x'
      'Y' => 'y'
      'Z' => 'z'
      _ => c
    }
    sb.write_char(lc)
  }
  sb.to_string()
}

///|
fn split_lines(s : String) -> Array[String] {
  let lines : Array[String] = []
  let mut sb = StringBuilder()
  for c in s {
    if c == '\n' {
      lines.push(sb.to_string())
      sb = StringBuilder()
    } else if c != '\r' {
      sb.write_char(c)
    }
  }
  let tail = sb.to_string()
  if tail.length() > 0 {
    lines.push(tail)
  }
  lines
}

///|
fn split_fields(line : String) -> Array[String] {
  let out : Array[String] = []
  let mut sb = StringBuilder()
  let mut has_chars = false
  for c in line {
    if c == ',' || c == ';' || c == ' ' || c == '\t' {
      if has_chars {
        out.push(sb.to_string())
        sb = StringBuilder()
        has_chars = false
      }
    } else {
      sb.write_char(c)
      has_chars = true
    }
  }
  if has_chars {
    out.push(sb.to_string())
  }
  out
}

///|
fn split_csv_headers(line : String) -> Array[String] {
  let mut has_delim = false
  for c in line {
    if c == ',' || c == ';' || c == '\t' {
      has_delim = true
      break
    }
  }
  if !has_delim {
    return split_fields(line)
  }
  let out : Array[String] = []
  let mut sb = StringBuilder()
  for c in line {
    if c == ',' || c == ';' || c == '\t' {
      let tok = trim_ascii(sb.to_string())
      if tok.length() > 0 {
        out.push(tok)
      }
      sb = StringBuilder()
    } else {
      sb.write_char(c)
    }
  }
  let last = trim_ascii(sb.to_string())
  if last.length() > 0 {
    out.push(last)
  }
  out
}

///|
fn pow10_pos(exp : Int32) -> Double {
  let mut base = 10.0
  let mut e = exp
  let mut res = 1.0
  while e > 0 {
    if e % 2 == 1 {
      res = res * base
    }
    e = e / 2
    if e > 0 {
      base = base * base
    }
  }
  res
}

///|
fn parse_double_str(raw : String) -> Double? {
  let s = trim_ascii(raw)
  let chars : Array[Char] = []
  for c in s {
    chars.push(c)
  }
  let n = chars.length()
  if n == 0 {
    return None
  }
  let mut idx = 0
  let mut sign = 1.0
  if chars[idx] == '-' {
    sign = -1.0
    idx = idx + 1
  } else if chars[idx] == '+' {
    idx = idx + 1
  }
  if idx >= n {
    return None
  }
  let mut mantissa = 0.0
  let mut digits = 0
  let mut dec_exp = 0
  while idx < n {
    let c = chars[idx]
    if c >= '0' && c <= '9' {
      mantissa = mantissa * 10.0 + (c.to_int() - 48).to_double()
      digits = digits + 1
      idx = idx + 1
    } else {
      break
    }
  }
  if idx < n && chars[idx] == '.' {
    idx = idx + 1
    while idx < n {
      let c = chars[idx]
      if c >= '0' && c <= '9' {
        mantissa = mantissa * 10.0 + (c.to_int() - 48).to_double()
        digits = digits + 1
        dec_exp = dec_exp - 1
        idx = idx + 1
      } else {
        break
      }
    }
  }
  if digits == 0 {
    return None
  }
  let mut exp_val = 0
  if idx < n && (chars[idx] == 'e' || chars[idx] == 'E') {
    idx = idx + 1
    let mut exp_sign = 1
    if idx < n && chars[idx] == '-' {
      exp_sign = -1
      idx = idx + 1
    } else if idx < n && chars[idx] == '+' {
      idx = idx + 1
    }
    let mut exp_digits = 0
    while idx < n {
      let c = chars[idx]
      if c >= '0' && c <= '9' {
        if exp_val < 10000 {
          exp_val = exp_val * 10 + (c.to_int() - 48)
        }
        exp_digits = exp_digits + 1
        idx = idx + 1
      } else {
        break
      }
    }
    if exp_digits == 0 {
      return None
    }
    exp_val = exp_val * exp_sign
  }
  if idx != n {
    return None
  }
  let total_exp = dec_exp + exp_val
  let value = if mantissa == 0.0 {
    0.0
  } else if total_exp > 308 {
    return None
  } else if total_exp < -324 {
    0.0
  } else if total_exp >= 0 {
    sign * mantissa * pow10_pos(total_exp)
  } else {
    let neg_exp = -total_exp
    if neg_exp <= 308 {
      sign * mantissa / pow10_pos(neg_exp)
    } else {
      let part = mantissa / pow10_pos(300)
      sign * part / pow10_pos(neg_exp - 300)
    }
  }
  if value.is_nan() || value.is_inf() {
    None
  } else {
    Some(value)
  }
}

///|
fn write_json_string(sb : StringBuilder, s : String) -> Unit {
  sb.write_char('"')
  for c in s {
    if c == '"' {
      sb.write_string("\\\"")
    } else if c == '\\' {
      sb.write_string("\\\\")
    } else if c == '\n' {
      sb.write_string("\\n")
    } else if c == '\r' {
      sb.write_string("\\r")
    } else if c == '\t' {
      sb.write_string("\\t")
    } else {
      let code = c.to_int()
      if code >= 32 {
        sb.write_char(c)
      }
    }
  }
  sb.write_char('"')
}

///|
fn write_json_double(sb : StringBuilder, v : Double) -> Unit {
  if v.is_nan() || v.is_inf() {
    sb.write_string("0.0")
  } else if v == 0.0 {
    sb.write_string("0.0")
  } else {
    sb.write_string(v.to_string())
  }
}

///|
fn write_json_double_array(sb : StringBuilder, arr : Array[Double]) -> Unit {
  sb.write_char('[')
  for i in 0..<arr.length() {
    if i > 0 {
      sb.write_char(',')
    }
    write_json_double(sb, arr[i])
  }
  sb.write_char(']')
}

///|
fn write_json_double_matrix(
  sb : StringBuilder,
  mat : Array[Array[Double]],
) -> Unit {
  sb.write_char('[')
  for i in 0..<mat.length() {
    if i > 0 {
      sb.write_char(',')
    }
    write_json_double_array(sb, mat[i])
  }
  sb.write_char(']')
}

///|
fn write_json_int_array(sb : StringBuilder, arr : Array[Int32]) -> Unit {
  sb.write_char('[')
  for i in 0..<arr.length() {
    if i > 0 {
      sb.write_char(',')
    }
    sb.write_string(arr[i].to_string())
  }
  sb.write_char(']')
}

///|
fn write_json_string_array(sb : StringBuilder, arr : Array[String]) -> Unit {
  sb.write_char('[')
  for i in 0..<arr.length() {
    if i > 0 {
      sb.write_char(',')
    }
    write_json_string(sb, arr[i])
  }
  sb.write_char(']')
}

///|
fn make_error_json(msg : String) -> String {
  let sb = StringBuilder()
  sb.write_string("{\"error\":")
  write_json_string(sb, msg)
  sb.write_char('}')
  sb.to_string()
}

///|
/// Continuous 3D TPMS Lattice Metamaterial objective model (4 decision variables):
///   x[0] = relative density rho in [0.12, 0.45]
///   x[1] = functional grading index g in [0.0, 0.35]
///   x[2] = topology morph t in [0.0, 1.0] (Primitive -> Gyroid -> Diamond -> I-WP)
///   x[3] = strut fillet ratio s in [0.0, 1.0]
/// Objectives: [E*/Es (Max), Relative Density (Min), Peak Stress Factor Kt (Min)]
fn tpms_3d_evaluate(
  x : Array[Double],
) -> Array[Double] raise @pareto.ParetoError {
  @pareto.validate_point(x)
  if x.length() != 4 {
    raise @pareto.DimensionMismatch(expected=4, actual=x.length())
  }
  let rho = x[0]
  let grading = x[1]
  let morph = x[2]
  let fillet = x[3]
  let c_mod = 0.44 + 0.24 * morph
  let exp_n = 1.85 - 0.33 * morph
  let kt_base = 1.58 + 0.44 * morph
  let rho_sqrt = rho.sqrt()
  let e_eff = c_mod *
    rho *
    rho_sqrt *
    (1.0 + 0.22 * grading) *
    (1.8 / exp_n) *
    (1.0 - 0.06 * fillet)
  let rho_eff = rho * (1.0 + 0.08 * grading * grading + 0.04 * fillet)
  let morph_dev = morph - 0.35
  let kt = kt_base / (rho_sqrt * (1.0 + 0.14 * grading) * (1.0 + 0.18 * fillet)) +
    0.42 * grading * grading +
    0.15 * morph_dev * morph_dev
  [e_eff, rho_eff, kt]
}

///|
fn dtlz2_3d_evaluate(
  x : Array[Double],
) -> Array[Double] raise @pareto.ParetoError {
  @pareto.dtlz2_evaluate(x, 3)
}

///|
fn tpms_3d_reference_front() -> Array[Array[Double]] raise @pareto.ParetoError {
  let dirs = [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize]
  let pool : Array[Array[Double]] = []
  for i_r in 0..<8 {
    let rho = 0.12 + i_r.to_double() * (0.33 / 7.0)
    for i_g in 0..<4 {
      let grading = i_g.to_double() * (0.35 / 3.0)
      for i_m in 0..<5 {
        let morph = i_m.to_double() * 0.25
        for i_f in 0..<3 {
          let fillet = i_f.to_double() * 0.5
          pool.push(tpms_3d_evaluate([rho, grading, morph, fillet]))
        }
      }
    }
  }
  @pareto.pareto_front(pool, directions=dirs)
}

///|
fn subsample_matrix(
  mat : Array[Array[Double]],
  max_len : Int32,
) -> Array[Array[Double]] {
  let n = mat.length()
  if n <= max_len || max_len <= 0 {
    return mat
  }
  let out : Array[Array[Double]] = []
  for k in 0..<max_len {
    let idx = k * (n - 1) / (max_len - 1)
    out.push(mat[idx])
  }
  out
}

///|
fn moead_divisions_for_pop(dim : Int32, target_pop : Int32) -> Int32 {
  if dim == 2 {
    if target_pop <= 5 {
      4
    } else {
      target_pop - 1
    }
  } else {
    // For 3D Das-Dennis simplex lattice, N = (H + 1) * (H + 2) / 2
    let mut best_h = 3
    let mut best_diff = 1000000
    for h in 3..<=14 {
      let count = (h + 1) * (h + 2) / 2
      let diff = if count >= target_pop {
        count - target_pop
      } else {
        target_pop - count
      }
      if diff < best_diff {
        best_diff = diff
        best_h = h
      }
    }
    best_h
  }
}

///|
fn sort_front_for_display(
  front : Array[Array[Double]],
  dirs : Array[@pareto.Direction],
) -> Array[Array[Double]] {
  let out = front.copy()
  let first_max = match dirs[0] {
    @pareto.Maximize => true
    @pareto.Minimize => false
  }
  out.sort_by(fn(a, b) {
    let cmp0 = if first_max {
      if a[0] > b[0] {
        -1
      } else if a[0] < b[0] {
        1
      } else {
        0
      }
    } else if a[0] < b[0] {
      -1
    } else if a[0] > b[0] {
      1
    } else {
      0
    }
    if cmp0 != 0 {
      cmp0
    } else if a.length() > 1 {
      if a[1] < b[1] {
        -1
      } else if a[1] > b[1] {
        1
      } else {
        0
      }
    } else {
      0
    }
  })
  out
}

///|
fn direction_strings(dirs : Array[@pareto.Direction]) -> Array[String] {
  dirs.map(fn(d) {
    match d {
      @pareto.Minimize => "min"
      @pareto.Maximize => "max"
    }
  })
}

///|
/// Run a multi-objective evolutionary solver (`nsga2`, `moead_tch`, `moead_pbi`, or `smsemoa`)
/// on a benchmark or engineering design problem (`tpms_3d`, `zdt1`, `zdt2`, `zdt3`, `dtlz2_3d`),
/// returning a JSON string with the extracted Pareto front, reference front, exact hypervolume
/// convergence history, quality indicators (`IGD+`, `GD+`, `R2`, `Spacing`), and MCDM selections.
#export_name("run_benchmark")
pub fn run_benchmark(
  problem : String,
  solver : String,
  pop_size : Int32,
  generations : Int32,
  seed : Int32,
) -> String {
  let prob_key = to_lower_ascii(trim_ascii(problem))
  let solver_key = to_lower_ascii(trim_ascii(solver))
  if pop_size < 4 || pop_size > 200 {
    return make_error_json("pop_size must be between 4 and 200")
  }
  if generations < 1 || generations > 300 {
    return make_error_json("generations must be between 1 and 300")
  }
  try {
    let seed_u64 = int_to_u64(seed)
    let (
      dim,
      n_vars,
      bounds,
      dirs,
      axis_labels,
      ref_point,
      ideal_point,
      ref_front_full,
      eval_fn,
    ) : (
      Int32,
      Int32,
      @pareto.Bounds,
      Array[@pareto.Direction],
      Array[String],
      Array[Double],
      Array[Double],
      Array[Array[Double]],
      (Array[Double]) -> Array[Double] raise @pareto.ParetoError,
    ) = match prob_key {
      "tpms_3d" =>
        (
          3,
          4,
          @pareto.Bounds::new([0.12, 0.0, 0.0, 0.0], [0.45, 0.35, 1.0, 1.0]),
          [@pareto.Maximize, @pareto.Minimize, @pareto.Minimize],
          ["E*/Es (Stiffness)", "Relative Density", "Stress Factor Kt"],
          [0.005, 0.52, 6.2],
          [0.28, 0.11, 1.8],
          tpms_3d_reference_front(),
          tpms_3d_evaluate,
        )
      "zdt1" =>
        (
          2,
          10,
          @pareto.Bounds::new(Array::make(10, 0.0), Array::make(10, 1.0)),
          [@pareto.Minimize, @pareto.Minimize],
          ["f1 (Objective 1)", "f2 (Objective 2)"],
          [1.1, 1.1],
          [0.0, 0.0],
          @pareto.zdt1_front(100),
          @pareto.zdt1_evaluate,
        )
      "zdt2" =>
        (
          2,
          10,
          @pareto.Bounds::new(Array::make(10, 0.0), Array::make(10, 1.0)),
          [@pareto.Minimize, @pareto.Minimize],
          ["f1 (Objective 1)", "f2 (Objective 2)"],
          [1.1, 1.1],
          [0.0, 0.0],
          @pareto.zdt2_front(100),
          @pareto.zdt2_evaluate,
        )
      "zdt3" =>
        (
          2,
          10,
          @pareto.Bounds::new(Array::make(10, 0.0), Array::make(10, 1.0)),
          [@pareto.Minimize, @pareto.Minimize],
          ["f1 (Objective 1)", "f2 (Objective 2)"],
          [1.1, 1.1],
          [0.0, -0.85],
          @pareto.zdt3_front(400),
          @pareto.zdt3_evaluate,
        )
      "dtlz2_3d" =>
        (
          3,
          7,
          @pareto.Bounds::new(Array::make(7, 0.0), Array::make(7, 1.0)),
          [@pareto.Minimize, @pareto.Minimize, @pareto.Minimize],
          ["f1", "f2", "f3"],
          [1.2, 1.2, 1.2],
          [0.0, 0.0, 0.0],
          @pareto.dtlz2_front(3, 12),
          dtlz2_3d_evaluate,
        )
      _ =>
        return make_error_json(
          "unsupported problem: \{problem} (expected tpms_3d, zdt1, zdt2, zdt3, or dtlz2_3d)",
        )
    }

    let result : @pareto.OptimizationResult = match solver_key {
      "nsga2" => {
        let cfg = @pareto.Nsga2Config::default(
          n_vars,
          population_size=pop_size,
          generations~,
          seed=seed_u64,
          directions=dirs,
        )
        @pareto.nsga2_optimize(bounds, eval_fn, cfg, hv_ref_point=ref_point)
      }
      "moead_tch" => {
        let divs = moead_divisions_for_pop(dim, pop_size)
        let cfg = @pareto.MoeadConfig::default(
          n_vars,
          dim,
          divs,
          generations~,
          decomposition=@pareto.DecompositionMethod::Tchebycheff,
          seed=seed_u64,
          directions=dirs,
        )
        @pareto.moead_optimize(bounds, eval_fn, cfg, hv_ref_point=ref_point)
      }
      "moead_pbi" => {
        let divs = moead_divisions_for_pop(dim, pop_size)
        let cfg = @pareto.MoeadConfig::default(
          n_vars,
          dim,
          divs,
          generations~,
          decomposition=@pareto.DecompositionMethod::Pbi(theta=5.0),
          seed=seed_u64,
          directions=dirs,
        )
        @pareto.moead_optimize(bounds, eval_fn, cfg, hv_ref_point=ref_point)
      }
      "smsemoa" => {
        let cfg = @pareto.SmsEmoaConfig::default(
          n_vars,
          ref_point,
          population_size=pop_size,
          generations~,
          seed=seed_u64,
          directions=dirs,
        )
        @pareto.smsemoa_optimize(bounds, eval_fn, cfg)
      }
      _ =>
        return make_error_json(
          "unsupported solver: \{solver} (expected nsga2, moead_tch, moead_pbi, or smsemoa)",
        )
    }

    let raw_objs = result.pareto_solutions.map(fn(s) { s.objectives })
    if raw_objs.is_empty() {
      return make_error_json("solver returned an empty Pareto front")
    }
    let clean_front = @pareto.pareto_front(raw_objs, directions=dirs)
    let front = sort_front_for_display(clean_front, dirs)
    let hv = if dim == 2 {
      @pareto.hypervolume_2d(front, ref_point, directions=dirs)
    } else if dim == 3 {
      @pareto.hypervolume_3d(front, ref_point, directions=dirs)
    } else {
      @pareto.hypervolume(front, ref_point, directions=dirs)
    }
    let hv_contribs = @pareto.hypervolume_contributions(
      front,
      ref_point,
      directions=dirs,
    )
    let igd_p = @pareto.igd_plus(front, ref_front_full, directions=dirs)
    let gd_p = @pareto.gd_plus(front, ref_front_full, directions=dirs)
    let r2_weights = if dim == 2 {
      @pareto.simplex_lattice_weights(2, 40)
    } else {
      @pareto.simplex_lattice_weights(3, 10)
    }
    let r2_val = @pareto.r2_indicator(
      front,
      r2_weights,
      ideal_point,
      directions=dirs,
    )
    let sp_val = @pareto.spacing(front, directions=dirs)
    let knee_idx = @pareto.knee_point_index(front, directions=dirs)
    let topsis_idx = @pareto.topsis_best(front, directions=dirs)
    let topsis_sc = @pareto.topsis_scores(front, directions=dirs)
    let ref_front_vis = subsample_matrix(ref_front_full, 160)

    let sb = StringBuilder()
    sb.write_string("{\"problem\":")
    write_json_string(sb, prob_key)
    sb.write_string(",\"solver\":")
    write_json_string(sb, solver_key)
    sb.write_string(",\"dim\":")
    sb.write_string(dim.to_string())
    sb.write_string(",\"directions\":")
    write_json_string_array(sb, direction_strings(dirs))
    sb.write_string(",\"axis_labels\":")
    write_json_string_array(sb, axis_labels)
    sb.write_string(",\"ref_point\":")
    write_json_double_array(sb, ref_point)
    sb.write_string(",\"front\":")
    write_json_double_matrix(sb, front)
    sb.write_string(",\"reference_front\":")
    write_json_double_matrix(sb, ref_front_vis)
    sb.write_string(",\"hv\":")
    write_json_double(sb, hv)
    sb.write_string(",\"hv_history\":")
    write_json_double_array(sb, result.hypervolume_history)
    sb.write_string(",\"hv_contributions\":")
    write_json_double_array(sb, hv_contribs)
    sb.write_string(",\"igd_plus\":")
    write_json_double(sb, igd_p)
    sb.write_string(",\"gd_plus\":")
    write_json_double(sb, gd_p)
    sb.write_string(",\"r2\":")
    write_json_double(sb, r2_val)
    sb.write_string(",\"spacing\":")
    write_json_double(sb, sp_val)
    sb.write_string(",\"knee_index\":")
    sb.write_string(knee_idx.to_string())
    sb.write_string(",\"topsis_index\":")
    sb.write_string(topsis_idx.to_string())
    sb.write_string(",\"topsis_scores\":")
    write_json_double_array(sb, topsis_sc)
    sb.write_string(",\"evaluations\":")
    sb.write_string(result.evaluations.to_string())
    sb.write_char('}')
    sb.to_string()
  } catch {
    err => make_error_json("\{err}")
  }
}

///|
fn parse_directions_csv(
  directions_csv : String,
  dim : Int32,
) -> Result[Array[@pareto.Direction], String] {
  let trimmed = trim_ascii(directions_csv)
  if trimmed.length() == 0 {
    return Ok(Array::make(dim, @pareto.Minimize))
  }
  let toks = split_fields(trimmed)
  if toks.length() != dim {
    return Err(
      "directions count (\{toks.length()}) must match objective dimension (\{dim})",
    )
  }
  let dirs : Array[@pareto.Direction] = []
  for i in 0..<toks.length() {
    let tok = to_lower_ascii(toks[i])
    match tok {
      "min" | "minimize" | "-" | "down" => dirs.push(@pareto.Minimize)
      "max" | "maximize" | "+" | "up" => dirs.push(@pareto.Maximize)
      _ =>
        return Err(
          "invalid direction '\{toks[i]}' at index \{i} (expected min or max)",
        )
    }
  }
  Ok(dirs)
}

///|
fn compute_auto_ref_point(
  points : Array[Array[Double]],
  dirs : Array[@pareto.Direction],
) -> Array[Double] {
  let dim = dirs.length()
  let lo = points[0].copy()
  let hi = points[0].copy()
  for i in 1..<points.length() {
    for j in 0..<dim {
      let v = points[i][j]
      if v < lo[j] {
        lo[j] = v
      }
      if v > hi[j] {
        hi[j] = v
      }
    }
  }
  let ref_pt = Array::make(dim, 0.0)
  for j in 0..<dim {
    let span = hi[j] - lo[j]
    let margin = if span > 1.0e-9 { 0.1 * span } else { 0.1 }
    ref_pt[j] = match dirs[j] {
      @pareto.Minimize => hi[j] + margin
      @pareto.Maximize => lo[j] - margin
    }
  }
  ref_pt
}

///|
fn parse_ref_csv(
  ref_csv : String,
  points : Array[Array[Double]],
  dirs : Array[@pareto.Direction],
) -> Result[Array[Double], String] {
  let dim = dirs.length()
  let trimmed = trim_ascii(ref_csv)
  if trimmed.length() == 0 {
    return Ok(compute_auto_ref_point(points, dirs))
  }
  let toks = split_fields(trimmed)
  if toks.length() != dim {
    return Err(
      "reference point dimension (\{toks.length()}) must match objective dimension (\{dim})",
    )
  }
  let out : Array[Double] = []
  for i in 0..<toks.length() {
    match parse_double_str(toks[i]) {
      Some(v) => out.push(v)
      None =>
        return Err(
          "invalid numeric value '\{toks[i]}' in reference point at index \{i}",
        )
    }
  }
  Ok(out)
}

///|
fn is_comment_line(trimmed : String) -> Bool {
  let mut idx = 0
  let mut first = ' '
  let mut second = ' '
  for c in trimmed {
    if idx == 0 {
      first = c
    } else if idx == 1 {
      second = c
      break
    }
    idx = idx + 1
  }
  first == '#' || (first == '/' && second == '/')
}

///|
/// Parse user-pasted 2D/3D/4D+ objective vectors (rows separated by newlines, values by
/// commas/semicolons/spaces, optional header row), extract the exact Pareto front, and compute
/// exact 2D/3D AVL or ND WFG hypervolume, exclusive HV contributions, spacing, knee-point,
/// and TOPSIS ranking. Returns clean JSON (or `{"error":"..."}`).
#export_name("evaluate_custom_front")
pub fn evaluate_custom_front(
  csv_text : String,
  directions_csv : String,
  ref_csv : String,
) -> String {
  let raw_lines = split_lines(csv_text)
  let non_empty : Array[String] = []
  for i in 0..<raw_lines.length() {
    let t = trim_ascii(raw_lines[i])
    if t.length() > 0 && !is_comment_line(t) {
      non_empty.push(t)
    }
  }
  if non_empty.is_empty() {
    return make_error_json(
      "input CSV is empty; paste at least one row of 2D/3D/4D numeric objectives",
    )
  }

  let mut start_row = 0
  let mut axis_labels : Array[String] = []
  let first_toks = split_fields(non_empty[0])
  let mut first_numeric_count = 0
  for j in 0..<first_toks.length() {
    match parse_double_str(first_toks[j]) {
      Some(_) => first_numeric_count = first_numeric_count + 1
      None => ()
    }
  }
  if first_toks.length() > 0 && first_numeric_count == 0 {
    axis_labels = split_csv_headers(non_empty[0])
    start_row = 1
  }

  let points : Array[Array[Double]] = []
  let mut dim = 0
  for r in start_row..<non_empty.length() {
    let toks = split_fields(non_empty[r])
    if toks.is_empty() {
      continue
    }
    let row : Array[Double] = []
    for c in 0..<toks.length() {
      match parse_double_str(toks[c]) {
        Some(v) => row.push(v)
        None =>
          return make_error_json(
            "failed to parse number '\{toks[c]}' on data row \{r + 1}, column \{c + 1}",
          )
      }
    }
    if dim == 0 {
      dim = row.length()
      if dim < 2 || dim > 6 {
        return make_error_json(
          "objective dimension must be between 2 and 6 for interactive exact HV (got \{dim})",
        )
      }
    } else if row.length() != dim {
      return make_error_json(
        "row \{r + 1} has \{row.length()} values, expected \{dim}",
      )
    }
    points.push(row)
  }

  if points.is_empty() {
    return make_error_json("no numeric objective rows found after header")
  }
  if axis_labels.length() != dim {
    axis_labels = Array::makei(dim, fn(j) { "f\{j + 1}" })
  }

  let dirs = match parse_directions_csv(directions_csv, dim) {
    Ok(d) => d
    Err(msg) => return make_error_json(msg)
  }
  let ref_point = match parse_ref_csv(ref_csv, points, dirs) {
    Ok(r) => r
    Err(msg) => return make_error_json(msg)
  }

  try {
    let front_indices = @pareto.pareto_front_indices(points, directions=dirs)
    let front : Array[Array[Double]] = []
    for i in 0..<front_indices.length() {
      front.push(points[front_indices[i]])
    }
    let hv = @pareto.hypervolume(front, ref_point, directions=dirs)
    let hv_contribs = @pareto.hypervolume_contributions(
      front,
      ref_point,
      directions=dirs,
    )
    let sp_val = @pareto.spacing(front, directions=dirs)
    let ms_val = @pareto.maximum_spread(front, directions=dirs)
    let knee_idx = @pareto.knee_point_index(front, directions=dirs)
    let knee_sc = @pareto.knee_scores(front, directions=dirs)
    let topsis_idx = @pareto.topsis_best(front, directions=dirs)
    let topsis_sc = @pareto.topsis_scores(front, directions=dirs)
    let topsis_ranked = @pareto.topsis_rank(front, directions=dirs)
    let algo_name = if dim == 2 {
      "Exact 2D Sweep O(N log N)"
    } else if dim == 3 {
      "Exact 3D Fonseca-Paquete-Lopez AVL O(N log N)"
    } else {
      "Exact \{dim}D WFG Recursive Slicing"
    }

    let sb = StringBuilder()
    sb.write_string("{\"dim\":")
    sb.write_string(dim.to_string())
    sb.write_string(",\"algorithm\":")
    write_json_string(sb, algo_name)
    sb.write_string(",\"total_points\":")
    sb.write_string(points.length().to_string())
    sb.write_string(",\"front_size\":")
    sb.write_string(front.length().to_string())
    sb.write_string(",\"directions\":")
    write_json_string_array(sb, direction_strings(dirs))
    sb.write_string(",\"axis_labels\":")
    write_json_string_array(sb, axis_labels)
    sb.write_string(",\"ref_point\":")
    write_json_double_array(sb, ref_point)
    sb.write_string(",\"all_points\":")
    write_json_double_matrix(sb, points)
    sb.write_string(",\"front\":")
    write_json_double_matrix(sb, front)
    sb.write_string(",\"front_indices\":")
    write_json_int_array(sb, front_indices)
    sb.write_string(",\"hv\":")
    write_json_double(sb, hv)
    sb.write_string(",\"hv_contributions\":")
    write_json_double_array(sb, hv_contribs)
    sb.write_string(",\"spacing\":")
    write_json_double(sb, sp_val)
    sb.write_string(",\"max_spread\":")
    write_json_double(sb, ms_val)
    sb.write_string(",\"knee_index\":")
    sb.write_string(knee_idx.to_string())
    sb.write_string(",\"knee_scores\":")
    write_json_double_array(sb, knee_sc)
    sb.write_string(",\"topsis_index\":")
    sb.write_string(topsis_idx.to_string())
    sb.write_string(",\"topsis_scores\":")
    write_json_double_array(sb, topsis_sc)
    sb.write_string(",\"topsis_ranking\":[")
    for i in 0..<topsis_ranked.length() {
      if i > 0 {
        sb.write_char(',')
      }
      let (idx, sc) = topsis_ranked[i]
      sb.write_char('[')
      sb.write_string(idx.to_string())
      sb.write_char(',')
      write_json_double(sb, sc)
      sb.write_char(']')
    }
    sb.write_string("]}")
    sb.to_string()
  } catch {
    err => make_error_json("\{err}")
  }
}
