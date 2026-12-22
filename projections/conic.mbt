///|
/// Lambert Conformal Conic projection (`lcc`), supporting both 1SP and 2SP forms
/// on spherical and ellipsoidal datums.
#derive(Debug, Eq)
pub(all) struct LccProj {
  e : Double
  n : Double
  f_ak : Double
  rho_0 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
  is_sphere : Bool
}

///|
pub fn LccProj::from_params(
  params : @parser.ProjParams,
) -> LccProj raise @types.ProjError {
  let lat_1_deg = match params.lat_1 {
    Some(v) => v
    None => params.lat_0
  }
  let lat_2_deg = match params.lat_2 {
    Some(v) => v
    None => lat_1_deg
  }
  let phi_0 = @types.deg_to_rad(params.lat_0)
  let phi_1 = @types.deg_to_rad(lat_1_deg)
  let phi_2 = @types.deg_to_rad(lat_2_deg)
  if (phi_1 + phi_2).abs() < 1.0e-10 {
    raise @types.ProjError::InvalidParameter(
      "lcc standard parallels lat_1 and lat_2 cannot be opposite (lat_1 + lat_2 == 0)",
    )
  }
  if phi_1.abs() >= @types.HALF_PI - 1.0e-10 ||
    phi_2.abs() >= @types.HALF_PI - 1.0e-10 {
    raise @types.ProjError::InvalidParameter(
      "lcc standard parallels must lie strictly inside (-90, 90)",
    )
  }
  let ellps = params.datum.ellipsoid
  let e = ellps.e2.sqrt()
  let is_sphere = e < 1.0e-10
  let secant = (phi_1 - phi_2).abs() >= 1.0e-10
  let sin1 = @math.sin(phi_1)
  let cos1 = @math.cos(phi_1)
  let (n, f_ak, rho_0) = if is_sphere {
    let n = if secant {
      @math.ln(cos1 / @math.cos(phi_2)) /
      @math.ln(
        @math.tan(0.5 * (@types.HALF_PI + phi_2)) /
        @math.tan(0.5 * (@types.HALF_PI + phi_1)),
      )
    } else {
      sin1
    }
    let f_ak = ellps.a *
      params.k_0 *
      cos1 *
      @math.pow(@math.tan(0.5 * (@types.HALF_PI + phi_1)), n) /
      n
    let sign_n = if n >= 0.0 { 1.0 } else { -1.0 }
    let rho_0 = if (@types.HALF_PI - phi_0 * sign_n).abs() < 1.0e-10 {
      0.0
    } else {
      f_ak / @math.pow(@math.tan(0.5 * (@types.HALF_PI + phi_0)), n)
    }
    (n, f_ak, rho_0)
  } else {
    let m1 = msfn(sin1, cos1, ellps.e2)
    let t1 = tsfn(phi_1, sin1, e)
    let n = if secant {
      let sin2 = @math.sin(phi_2)
      let m2 = msfn(sin2, @math.cos(phi_2), ellps.e2)
      let t2 = tsfn(phi_2, sin2, e)
      @math.ln(m1 / m2) / @math.ln(t1 / t2)
    } else {
      sin1
    }
    let f_ak = ellps.a * params.k_0 * m1 / (n * @math.pow(t1, n))
    let sign_n = if n >= 0.0 { 1.0 } else { -1.0 }
    let rho_0 = if (@types.HALF_PI - phi_0 * sign_n).abs() < 1.0e-10 {
      0.0
    } else {
      f_ak * @math.pow(tsfn(phi_0, @math.sin(phi_0), e), n)
    }
    (n, f_ak, rho_0)
  }
  {
    e,
    n,
    f_ak,
    rho_0,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
    is_sphere,
  }
}

///|
pub fn LccProj::forward(
  self : LccProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let sign_n = if self.n >= 0.0 { 1.0 } else { -1.0 }
  if (@types.HALF_PI + lat_rad * sign_n).abs() < 1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "lcc singularity at pole opposite to cone apex",
    )
  }
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let rho = if (@types.HALF_PI - lat_rad * sign_n).abs() < 1.0e-10 {
    0.0
  } else if self.is_sphere {
    self.f_ak / @math.pow(@math.tan(0.5 * (@types.HALF_PI + lat_rad)), self.n)
  } else {
    self.f_ak * @math.pow(tsfn(lat_rad, @math.sin(lat_rad), self.e), self.n)
  }
  let theta = self.n * dlon
  let x_m = self.x_0 + rho * @math.sin(theta)
  let y_m = self.y_0 + self.rho_0 - rho * @math.cos(theta)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn LccProj::inverse(
  self : LccProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_r = x * self.to_meter - self.x_0
  let y_r = self.rho_0 - (y * self.to_meter - self.y_0)
  let (theta, rho) = if self.n < 0.0 {
    (@math.atan2(-x_r, -y_r), -@math.hypot(x_r, y_r))
  } else {
    (@math.atan2(x_r, y_r), @math.hypot(x_r, y_r))
  }
  let raw_lon = self.lon_0 + theta / self.n
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let lat = if rho.abs() < 1.0e-12 {
    if self.n >= 0.0 {
      @types.HALF_PI
    } else {
      -@types.HALF_PI
    }
  } else if self.is_sphere {
    2.0 * @math.atan(@math.pow(self.f_ak / rho, 1.0 / self.n)) - @types.HALF_PI
  } else {
    let t = @math.pow(rho / self.f_ak, 1.0 / self.n)
    phi2(t, self.e)
  }
  @types.Coord2D::new(lon, lat)
}

///|
/// Albers Equal Area Conic projection (`aea`, e.g. EPSG:5070 CONUS Albers & China Albers).
#derive(Debug, Eq)
pub(all) struct AeaProj {
  a : Double
  e : Double
  e2 : Double
  one_minus_e2 : Double
  n : Double
  c : Double
  rho_0 : Double
  q_p : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn AeaProj::from_params(
  params : @parser.ProjParams,
) -> AeaProj raise @types.ProjError {
  let lat_1_deg = match params.lat_1 {
    Some(v) => v
    None => params.lat_0
  }
  let lat_2_deg = match params.lat_2 {
    Some(v) => v
    None => lat_1_deg
  }
  let phi_0 = @types.deg_to_rad(params.lat_0)
  let phi_1 = @types.deg_to_rad(lat_1_deg)
  let phi_2 = @types.deg_to_rad(lat_2_deg)
  if (phi_1 + phi_2).abs() < 1.0e-10 {
    raise @types.ProjError::InvalidParameter(
      "aea standard parallels lat_1 and lat_2 cannot be opposite (lat_1 + lat_2 == 0)",
    )
  }
  let ellps = params.datum.ellipsoid
  let e2 = ellps.e2
  let e = e2.sqrt()
  let one_minus_e2 = 1.0 - e2
  let sin1 = @math.sin(phi_1)
  let m1 = msfn(sin1, @math.cos(phi_1), e2)
  let q1 = qsfn(sin1, e, one_minus_e2)
  let n = if (phi_1 - phi_2).abs() >= 1.0e-10 {
    let sin2 = @math.sin(phi_2)
    let m2 = msfn(sin2, @math.cos(phi_2), e2)
    let q2 = qsfn(sin2, e, one_minus_e2)
    (m1 * m1 - m2 * m2) / (q2 - q1)
  } else {
    sin1
  }
  let c = m1 * m1 + n * q1
  let q0 = qsfn(@math.sin(phi_0), e, one_minus_e2)
  let val0 = c - n * q0
  if val0 < -1.0e-12 {
    raise @types.ProjError::InvalidParameter(
      "aea origin latitude out of domain",
    )
  }
  let rho_0 = ellps.a * (if val0 < 0.0 { 0.0 } else { val0 }).sqrt() / n
  let q_p = qsfn(1.0, e, one_minus_e2)
  {
    a: ellps.a,
    e,
    e2,
    one_minus_e2,
    n,
    c,
    rho_0,
    q_p,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
fn clamp_unit(v : Double) -> Double {
  if v > 1.0 {
    1.0
  } else if v < -1.0 {
    -1.0
  } else {
    v
  }
}

///|
pub fn AeaProj::forward(
  self : AeaProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let q = qsfn(@math.sin(lat_rad), self.e, self.one_minus_e2)
  let val = self.c - self.n * q
  if val < -1.0e-12 {
    raise @types.ProjError::OutOfDomain("aea latitude out of projection domain")
  }
  let rho = self.a * (if val < 0.0 { 0.0 } else { val }).sqrt() / self.n
  let theta = self.n * dlon
  let x_m = self.x_0 + rho * @math.sin(theta)
  let y_m = self.y_0 + self.rho_0 - rho * @math.cos(theta)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn AeaProj::inverse(
  self : AeaProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_r = x * self.to_meter - self.x_0
  let y_r = self.rho_0 - (y * self.to_meter - self.y_0)
  let rho = @math.hypot(x_r, y_r)
  let theta = if self.n < 0.0 {
    @math.atan2(-x_r, -y_r)
  } else {
    @math.atan2(x_r, y_r)
  }
  let raw_lon = self.lon_0 + theta / self.n
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let rho_scaled = rho * self.n / self.a
  let q = (self.c - rho_scaled * rho_scaled) / self.n

  let lat = if self.e < 1.0e-10 {
    @math.asin(clamp_unit(0.5 * q))
  } else if q.abs() >= self.q_p - 1.0e-12 {
    if q >= 0.0 {
      @types.HALF_PI
    } else {
      -@types.HALF_PI
    }
  } else {
    let mut phi = @math.asin(clamp_unit(0.5 * q))
    let mut converged = false
    for _i = 0; _i < 15; _i = _i + 1 {
      let sin_p = @math.sin(phi)
      let cos_p = @math.cos(phi)
      if cos_p.abs() < 1.0e-12 {
        converged = true
        break
      }
      let con = self.e * sin_p
      let com = 1.0 - con * con
      let dphi = 0.5 *
        com *
        com /
        cos_p *
        (
          q / self.one_minus_e2 -
          sin_p / com +
          0.5 / self.e * @math.ln((1.0 - con) / (1.0 + con))
        )
      phi = phi + dphi
      if dphi.abs() < 1.0e-13 {
        converged = true
        break
      }
    }
    if !converged {
      raise @types.ProjError::ConvergenceError(
        "aea inverse latitude failed to converge",
      )
    }
    phi
  }
  @types.Coord2D::new(lon, lat)
}
