///|
fn generate_simplex_rec(
  m : Int32,
  idx : Int32,
  rem : Int32,
  denom : Double,
  current : Array[Int32],
  out : Array[Array[Double]],
) -> Unit {
  if idx == m - 1 {
    current[idx] = rem
    let vec = Array::make(m, 0.0)
    for j in 0..<m {
      vec[j] = current[j].to_double() / denom
    }
    out.push(vec)
    return
  }
  let mut k = rem
  while k >= 0 {
    current[idx] = k
    generate_simplex_rec(m, idx + 1, rem - k, denom, current, out)
    k = k - 1
  }
}

///|
/// Generate structured Das & Dennis (1998) unit-simplex reference weight vectors
/// satisfying `w_j >= 0` and `sum_j w_j = 1`, with cardinality `C(divisions + n_objectives - 1, n_objectives - 1)`.
/// When `divisions == 0`, returns the single equal-weight centroid `[1/M, ..., 1/M]`.
pub fn simplex_lattice_weights(
  n_objectives : Int32,
  divisions : Int32,
) -> Array[Array[Double]] raise ParetoError {
  if n_objectives <= 0 {
    raise InvalidParameter("n_objectives must be positive")
  }
  if divisions < 0 {
    raise InvalidParameter("divisions must be non-negative")
  }
  if n_objectives == 1 {
    return [[1.0]]
  }
  if divisions == 0 {
    let w = 1.0 / n_objectives.to_double()
    return [Array::make(n_objectives, w)]
  }
  let out : Array[Array[Double]] = []
  let current = Array::make(n_objectives, 0)
  generate_simplex_rec(
    n_objectives,
    0,
    divisions,
    divisions.to_double(),
    current,
    out,
  )
  out
}
