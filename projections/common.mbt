///|
/// Wrap angle in radians into `[-PI, PI]`.
pub fn wrap_lon(lon_rad : Double) -> Double {
  let mut x = lon_rad
  while x > @types.PI {
    x = x - @types.TWO_PI
  }
  while x < -@types.PI {
    x = x + @types.TWO_PI
  }
  x
}

///|
/// Conformal colatitude function `tsfn(phi, sin_phi, e)` (Snyder Eq. 7-7 / PROJ `pj_tsfn`).
pub fn tsfn(phi : Double, sin_phi : Double, e : Double) -> Double {
  let e_sin = e * sin_phi
  @math.tan(0.5 * (@types.HALF_PI - phi)) /
  @math.pow((1.0 - e_sin) / (1.0 + e_sin), 0.5 * e)
}

///|
/// Iterative inverse of `tsfn` (Snyder Eq. 7-9 / PROJ `pj_phi2`).
pub fn phi2(ts : Double, e : Double) -> Double raise @types.ProjError {
  let half_e = 0.5 * e
  let mut phi = @types.HALF_PI - 2.0 * @math.atan(ts)
  for _i = 0; _i < 15; _i = _i + 1 {
    let con = e * @math.sin(phi)
    let dphi = @types.HALF_PI -
      2.0 * @math.atan(ts * @math.pow((1.0 - con) / (1.0 + con), half_e)) -
      phi
    phi = phi + dphi
    if dphi.abs() <= 1.0e-13 {
      return phi
    }
  }
  raise @types.ProjError::ConvergenceError(
    "phi2 failed to converge within 15 iterations",
  )
}

///|
/// Ellipsoidal parallel radius factor `m(phi) = cos(phi) / sqrt(1 - e^2 sin^2(phi))`.
pub fn msfn(sin_phi : Double, cos_phi : Double, e2 : Double) -> Double {
  cos_phi / (1.0 - e2 * sin_phi * sin_phi).sqrt()
}

///|
/// Authalic latitude factor `q(phi)` (Snyder Eq. 3-12 / PROJ `pj_qsfn`).
pub fn qsfn(sin_phi : Double, e : Double, one_minus_e2 : Double) -> Double {
  if e < 1.0e-10 {
    return 2.0 * sin_phi
  }
  let con = e * sin_phi
  one_minus_e2 *
  (sin_phi / (1.0 - con * con) - 0.5 / e * @math.ln((1.0 - con) / (1.0 + con)))
}
