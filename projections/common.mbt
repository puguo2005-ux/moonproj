///|
/// Wrap angle in radians into `[-PI, PI]` in guaranteed O(1) time (immune to huge values, Inf, or NaN).
pub fn wrap_lon(lon_rad : Double) -> Double {
  if lon_rad.is_nan() || lon_rad.is_inf() {
    return lon_rad
  }
  if lon_rad >= -@types.PI && lon_rad <= @types.PI {
    return lon_rad
  }
  let mut x = lon_rad -
    @types.TWO_PI * ((lon_rad + @types.PI) / @types.TWO_PI).floor()
  if x > @types.PI {
    x = x - @types.TWO_PI
  } else if x < -@types.PI {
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
/// Ellipsoidal meridian arc length `M(phi)` from the equator (meters), Snyder Eq. 3-21.
pub fn meridian_arc(phi : Double, a : Double, e2 : Double) -> Double {
  if e2 < 1.0e-12 {
    return a * phi
  }
  let e4 = e2 * e2
  let e6 = e4 * e2
  let c0 = 1.0 - e2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0
  let c2 = 3.0 * e2 / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0
  let c4 = 15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0
  let c6 = 35.0 * e6 / 3072.0
  a *
  (
    c0 * phi -
    c2 * @math.sin(2.0 * phi) +
    c4 * @math.sin(4.0 * phi) -
    c6 * @math.sin(6.0 * phi)
  )
}

///|
/// Exact inverse of `meridian_arc`: recover geodetic latitude `phi` (radians)
/// from meridian arc length `m` (meters) via Newton-Raphson iteration.
pub fn inv_meridian_arc(
  m : Double,
  a : Double,
  e2 : Double,
) -> Double raise @types.ProjError {
  if m.is_nan() || m.is_inf() {
    raise @types.ProjError::OutOfDomain(
      "inv_meridian_arc requires finite input",
    )
  }
  if e2 < 1.0e-12 {
    return m / a
  }
  let e4 = e2 * e2
  let e6 = e4 * e2
  let c0 = 1.0 - e2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0
  let c2 = 3.0 * e2 / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0
  let c4 = 15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0
  let c6 = 35.0 * e6 / 3072.0
  let mut phi = m / (a * c0)
  for _i = 0; _i < 12; _i = _i + 1 {
    let f_val = a *
      (
        c0 * phi -
        c2 * @math.sin(2.0 * phi) +
        c4 * @math.sin(4.0 * phi) -
        c6 * @math.sin(6.0 * phi)
      ) -
      m
    let df = a *
      (
        c0 -
        2.0 * c2 * @math.cos(2.0 * phi) +
        4.0 * c4 * @math.cos(4.0 * phi) -
        6.0 * c6 * @math.cos(6.0 * phi)
      )
    let dphi = f_val / df
    phi = phi - dphi
    if dphi.abs() < 1.0e-14 {
      return phi
    }
  }
  raise @types.ProjError::ConvergenceError(
    "inv_meridian_arc failed to converge",
  )
}

///|
/// Clamp a floating-point value to `[-1.0, 1.0]`.
pub fn clamp_unit(v : Double) -> Double {
  if v > 1.0 {
    1.0
  } else if v < -1.0 {
    -1.0
  } else {
    v
  }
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

///|
/// Recover geodetic latitude `phi` (radians) from authalic parameter `q`
/// using Snyder Eq. 3-16 Newton iteration.
pub fn phi_from_q(
  q : Double,
  e : Double,
  one_minus_e2 : Double,
  q_p : Double,
) -> Double raise @types.ProjError {
  if e < 1.0e-10 {
    return @math.asin(clamp_unit(0.5 * q))
  }
  if q.abs() >= q_p - 1.0e-12 {
    return if q >= 0.0 { @types.HALF_PI } else { -@types.HALF_PI }
  }
  let mut phi = @math.asin(clamp_unit(0.5 * q))
  for _i = 0; _i < 15; _i = _i + 1 {
    let sin_p = @math.sin(phi)
    let cos_p = @math.cos(phi)
    if cos_p.abs() < 1.0e-12 {
      return phi
    }
    let con = e * sin_p
    let com = 1.0 - con * con
    let dphi = 0.5 *
      com *
      com /
      cos_p *
      (
        q / one_minus_e2 -
        sin_p / com +
        0.5 / e * @math.ln((1.0 - con) / (1.0 + con))
      )
    phi = phi + dphi
    if dphi.abs() < 1.0e-13 {
      return phi
    }
  }
  raise @types.ProjError::ConvergenceError(
    "authalic inverse latitude failed to converge",
  )
}
