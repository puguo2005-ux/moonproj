///|
/// Cylindrical Equal Area projection (`cea`, e.g. Behrmann, Gall-Peters, EPSG:6933 EASE-Grid 2.0).
#derive(Debug, Eq)
pub(all) struct CeaProj {
  a : Double
  e : Double
  one_minus_e2 : Double
  q_p : Double
  k0 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn CeaProj::from_params(
  params : @parser.ProjParams,
) -> CeaProj raise @types.ProjError {
  let ellps = params.datum.ellipsoid
  let e2 = ellps.e2
  let e = e2.sqrt()
  let one_minus_e2 = 1.0 - e2
  let q_p = qsfn(1.0, e, one_minus_e2)
  let k0 = match params.lat_ts {
    Some(ts_deg) => {
      let phi_ts = @types.deg_to_rad(ts_deg)
      if phi_ts.abs() >= @types.HALF_PI - 1.0e-10 {
        raise @types.ProjError::InvalidParameter(
          "cea +lat_ts must lie strictly inside (-90, 90)",
        )
      }
      msfn(@math.sin(phi_ts), @math.cos(phi_ts), e2)
    }
    None => params.k_0
  }
  {
    a: ellps.a,
    e,
    one_minus_e2,
    q_p,
    k0,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn CeaProj::forward(
  self : CeaProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let q = qsfn(@math.sin(lat_rad), self.e, self.one_minus_e2)
  let x_m = self.x_0 + self.a * self.k0 * dlon
  let y_m = self.y_0 + 0.5 * self.a * q / self.k0
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn CeaProj::inverse(
  self : CeaProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let raw_lon = self.lon_0 + x_m / (self.a * self.k0)
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let q = 2.0 * self.k0 * y_m / self.a
  if q.abs() > self.q_p + 1.0e-9 {
    raise @types.ProjError::OutOfDomain("cea inverse y exceeds pole extent")
  }
  let lat = phi_from_q(q, self.e, self.one_minus_e2, self.q_p)
  @types.Coord2D::new(lon, lat)
}

///|
/// Cassini-Soldner ellipsoidal projection (`cass`).
#derive(Debug, Eq)
pub(all) struct CassProj {
  a : Double
  e2 : Double
  ep2 : Double
  m0 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn CassProj::from_params(params : @parser.ProjParams) -> CassProj {
  let ellps = params.datum.ellipsoid
  let lat_0 = @types.deg_to_rad(params.lat_0)
  let m0 = meridian_arc(lat_0, ellps.a, ellps.e2)
  {
    a: ellps.a,
    e2: ellps.e2,
    ep2: ellps.ep2,
    m0,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn CassProj::forward(
  self : CassProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let sin_p = @math.sin(lat_rad)
  let cos_p = @math.cos(lat_rad)
  let m = meridian_arc(lat_rad, self.a, self.e2)
  if cos_p.abs() < 1.0e-12 {
    return @types.Coord2D::new(
      self.x_0 / self.to_meter,
      (self.y_0 + m - self.m0) / self.to_meter,
    )
  }
  let tan_p = sin_p / cos_p
  let t = tan_p * tan_p
  let n = self.a / (1.0 - self.e2 * sin_p * sin_p).sqrt()
  let a_term = dlon * cos_p
  let a2 = a_term * a_term
  let c = self.ep2 * cos_p * cos_p
  let x_m = self.x_0 +
    n *
    a_term *
    (1.0 - t * a2 / 6.0 - (8.0 - t + 8.0 * c) * t * a2 * a2 / 120.0)
  let y_m = self.y_0 +
    m -
    self.m0 +
    n * tan_p * a2 * (0.5 + (5.0 - t + 6.0 * c) * a2 / 24.0)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn CassProj::inverse(
  self : CassProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  if x_m.is_nan() || x_m.is_inf() || y_m.is_nan() || y_m.is_inf() {
    raise @types.ProjError::OutOfDomain(
      "cass inverse requires finite coordinates",
    )
  }
  let max_m = meridian_arc(@types.HALF_PI, self.a, self.e2)
  let m1 = self.m0 + y_m
  if m1.abs() > max_m + 1.0 || x_m.abs() > @types.HALF_PI * self.a {
    raise @types.ProjError::OutOfDomain(
      "cass inverse point outside valid domain",
    )
  }
  let phi1 = inv_meridian_arc(m1, self.a, self.e2)
  let cos1 = @math.cos(phi1)
  if cos1.abs() < 1.0e-7 {
    if x_m.abs() > 1.0e3 {
      raise @types.ProjError::OutOfDomain(
        "cass inverse near pole with large easting",
      )
    }
    return @types.Coord2D::new(self.lon_0, phi1)
  }
  let sin1 = @math.sin(phi1)
  let tan1 = sin1 / cos1
  let t1 = tan1 * tan1
  let denom = 1.0 - self.e2 * sin1 * sin1
  let n1 = self.a / denom.sqrt()
  let r1 = self.a * (1.0 - self.e2) / (denom * denom.sqrt())
  let d = x_m / n1
  let d2 = d * d
  let lat = phi1 - n1 * tan1 / r1 * d2 * (0.5 - (1.0 + 3.0 * t1) * d2 / 24.0)
  if lat.is_nan() || lat.is_inf() || lat.abs() > @types.HALF_PI + 1.0e-6 {
    raise @types.ProjError::OutOfDomain(
      "cass inverse latitude outside [-90, 90]",
    )
  }
  let dlon = d *
    (1.0 - t1 * d2 / 3.0 + (1.0 + 3.0 * t1) * t1 * d2 * d2 / 15.0) /
    cos1
  if dlon.is_nan() ||
    dlon.is_inf() ||
    (!self.over && dlon.abs() > @types.PI + 1.0e-6) {
    raise @types.ProjError::OutOfDomain(
      "cass inverse longitude outside [-180, 180]",
    )
  }
  let raw_lon = self.lon_0 + dlon
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let clamped_lat = if lat > @types.HALF_PI {
    @types.HALF_PI
  } else if lat < -@types.HALF_PI {
    -@types.HALF_PI
  } else {
    lat
  }
  @types.Coord2D::new(lon, clamped_lat)
}

///|
/// Equidistant Conic ellipsoidal projection (`eqdc`, 1SP and 2SP).
#derive(Debug, Eq)
pub(all) struct EqdcProj {
  a : Double
  e2 : Double
  n : Double
  g : Double
  rho_0 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn EqdcProj::from_params(
  params : @parser.ProjParams,
) -> EqdcProj raise @types.ProjError {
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
      "eqdc standard parallels cannot be opposite (lat_1 + lat_2 == 0)",
    )
  }
  let ellps = params.datum.ellipsoid
  let m1 = msfn(@math.sin(phi_1), @math.cos(phi_1), ellps.e2)
  let ml1 = meridian_arc(phi_1, ellps.a, ellps.e2) / ellps.a
  let n = if (phi_1 - phi_2).abs() >= 1.0e-10 {
    let m2 = msfn(@math.sin(phi_2), @math.cos(phi_2), ellps.e2)
    let ml2 = meridian_arc(phi_2, ellps.a, ellps.e2) / ellps.a
    (m1 - m2) / (ml2 - ml1)
  } else {
    @math.sin(phi_1)
  }
  let g = m1 / n + ml1
  let ml0 = meridian_arc(phi_0, ellps.a, ellps.e2) / ellps.a
  let rho_0 = ellps.a * (g - ml0)
  {
    a: ellps.a,
    e2: ellps.e2,
    n,
    g,
    rho_0,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn EqdcProj::forward(
  self : EqdcProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let ml = meridian_arc(lat_rad, self.a, self.e2) / self.a
  let rho = self.a * (self.g - ml)
  let theta = self.n * dlon
  let x_m = self.x_0 + rho * @math.sin(theta)
  let y_m = self.y_0 + self.rho_0 - rho * @math.cos(theta)
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn EqdcProj::inverse(
  self : EqdcProj,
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
  let ml = self.g - rho / self.a
  let lat = inv_meridian_arc(ml * self.a, self.a, self.e2)
  if lat.is_nan() || lat.is_inf() || lat.abs() > @types.HALF_PI + 1.0e-7 {
    raise @types.ProjError::OutOfDomain(
      "eqdc inverse latitude outside [-90, 90]",
    )
  }
  let clamped_lat = if lat > @types.HALF_PI {
    @types.HALF_PI
  } else if lat < -@types.HALF_PI {
    -@types.HALF_PI
  } else {
    lat
  }
  @types.Coord2D::new(lon, clamped_lat)
}

///|
/// American Polyconic ellipsoidal projection (`poly`).
#derive(Debug, Eq)
pub(all) struct PolyProj {
  a : Double
  e2 : Double
  m0 : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn PolyProj::from_params(params : @parser.ProjParams) -> PolyProj {
  let ellps = params.datum.ellipsoid
  let lat_0 = @types.deg_to_rad(params.lat_0)
  let m0 = meridian_arc(lat_0, ellps.a, ellps.e2)
  {
    a: ellps.a,
    e2: ellps.e2,
    m0,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn PolyProj::forward(
  self : PolyProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  if lat_rad.abs() < 1.0e-10 {
    let x_m = self.x_0 + self.a * dlon
    let y_m = self.y_0 - self.m0
    return @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
  }
  let sin_p = @math.sin(lat_rad)
  let cos_p = @math.cos(lat_rad)
  let n = self.a / (1.0 - self.e2 * sin_p * sin_p).sqrt()
  let cot_p = cos_p / sin_p
  let e_ang = dlon * sin_p
  let x_m = self.x_0 + n * cot_p * @math.sin(e_ang)
  let y_m = self.y_0 +
    meridian_arc(lat_rad, self.a, self.e2) -
    self.m0 +
    n * cot_p * (1.0 - @math.cos(e_ang))
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn PolyProj::inverse(
  self : PolyProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let ym_adj = y_m + self.m0
  if ym_adj.abs() < 1.0e-10 {
    let raw_lon = self.lon_0 + x_m / self.a
    let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
    return @types.Coord2D::new(lon, 0.0)
  }
  let a_val = ym_adj / self.a
  let b_val = x_m / self.a * (x_m / self.a) + a_val * a_val
  let mut phi = a_val
  for _i = 0; _i < 20; _i = _i + 1 {
    let sin_p = @math.sin(phi)
    let cos_p = @math.cos(phi)
    let sin_2p = @math.sin(2.0 * phi)
    if cos_p.abs() < 1.0e-12 || sin_p.abs() < 1.0e-12 || sin_2p.abs() < 1.0e-12 {
      raise @types.ProjError::OutOfDomain(
        "poly inverse hit polar or equatorial singularity",
      )
    }
    let tan_p = sin_p / cos_p
    let om = 1.0 - self.e2 * sin_p * sin_p
    let sqrt_om = om.sqrt()
    let c = sqrt_om * tan_p
    let ma = meridian_arc(phi, self.a, self.e2) / self.a
    // Derivative d(M/a)/dphi = (1 - e^2) / (1 - e^2 sin^2(phi))^(3/2)
    let mp = (1.0 - self.e2) / (om * sqrt_om)
    let num = a_val * (c * ma + 1.0) - ma - 0.5 * (ma * ma + b_val) * c
    let den = self.e2 *
      sin_2p *
      (ma * ma + b_val - 2.0 * a_val * ma) /
      (4.0 * c) +
      (a_val - ma) * (c * mp - 2.0 / sin_2p) -
      mp
    if den.is_nan() || den.is_inf() || den.abs() < 1.0e-15 {
      raise @types.ProjError::OutOfDomain("poly inverse singular derivative")
    }
    let dphi = num / den
    phi = phi - dphi
    if phi.is_nan() || phi.is_inf() {
      raise @types.ProjError::OutOfDomain("poly inverse diverged")
    }
    if dphi.abs() < 1.0e-13 {
      if phi.abs() > @types.HALF_PI + 1.0e-7 {
        raise @types.ProjError::OutOfDomain(
          "poly inverse latitude outside [-90, 90]",
        )
      }
      let sin_f = @math.sin(phi)
      let c_f = (1.0 - self.e2 * sin_f * sin_f).sqrt() * @math.tan(phi)
      let arg = x_m * c_f / self.a
      if arg.abs() > 1.0 + 1.0e-7 {
        raise @types.ProjError::OutOfDomain(
          "poly inverse point outside map extent",
        )
      }
      let raw_lon = self.lon_0 + @math.asin(clamp_unit(arg)) / sin_f
      let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
      let clamped_phi = if phi > @types.HALF_PI {
        @types.HALF_PI
      } else if phi < -@types.HALF_PI {
        -@types.HALF_PI
      } else {
        phi
      }
      return @types.Coord2D::new(lon, clamped_phi)
    }
  }
  raise @types.ProjError::ConvergenceError("poly inverse failed to converge")
}
