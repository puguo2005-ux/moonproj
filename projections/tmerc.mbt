///|
/// Extended Transverse Mercator (`tmerc` / `utm`) using Karney (2011) 6th-order
/// Krüger series (matching PROJ `etmerc` to sub-millimeter accuracy).
#derive(Debug, Eq)
pub(all) struct TmercProj {
  e : Double
  e2 : Double
  qn : Double
  zb : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
  a1 : Double
  a2 : Double
  a3 : Double
  a4 : Double
  a5 : Double
  a6 : Double
  b1 : Double
  b2 : Double
  b3 : Double
  b4 : Double
  b5 : Double
  b6 : Double
}

///|
fn tmerc_taup_from_tau(tau : Double, e : Double) -> Double {
  if e < 1.0e-12 {
    return tau
  }
  let sig = @math.sinh(e * @math.atanh(e * tau / @math.hypot(1.0, tau)))
  tau * @math.hypot(1.0, sig) - sig * @math.hypot(1.0, tau)
}

///|
fn tmerc_tau_from_taup(taup : Double, e : Double, e2 : Double) -> Double {
  if e < 1.0e-12 {
    return taup
  }
  let one_minus_e2 = 1.0 - e2
  let mut tau = taup / one_minus_e2
  for _i = 0; _i < 10; _i = _i + 1 {
    let tau_i = tmerc_taup_from_tau(tau, e)
    let dtau = (taup - tau_i) /
      @math.hypot(1.0, tau_i) *
      (1.0 + one_minus_e2 * tau * tau) /
      (one_minus_e2 * @math.hypot(1.0, tau))
    tau = tau + dtau
    if dtau.abs() <= 1.0e-14 * (1.0 + tau.abs()) {
      break
    }
  }
  tau
}

///|
pub fn TmercProj::from_params(params : @parser.ProjParams) -> TmercProj {
  let ellps = params.datum.ellipsoid
  let f = ellps.f
  let e2 = ellps.e2
  let e = e2.sqrt()
  let n = f / (2.0 - f)
  let n2 = n * n
  let n3 = n2 * n
  let n4 = n2 * n2
  let n5 = n4 * n
  let n6 = n3 * n3

  let a_rect = ellps.a / (1.0 + n) * (1.0 + n2 / 4.0 + n4 / 64.0 + n6 / 256.0)
  let qn = params.k_0 * a_rect

  // Karney (2011) Table 1: 6th-order forward (alpha) and inverse (beta) series coefficients
  let a1 = n / 2.0 -
    2.0 * n2 / 3.0 +
    5.0 * n3 / 16.0 +
    41.0 * n4 / 180.0 -
    127.0 * n5 / 288.0 +
    7891.0 * n6 / 37800.0
  let a2 = 13.0 * n2 / 48.0 -
    3.0 * n3 / 5.0 +
    557.0 * n4 / 1440.0 +
    281.0 * n5 / 630.0 -
    1983433.0 * n6 / 1935360.0
  let a3 = 61.0 * n3 / 240.0 -
    103.0 * n4 / 140.0 +
    15061.0 * n5 / 26880.0 +
    167603.0 * n6 / 181440.0
  let a4 = 49561.0 * n4 / 161280.0 -
    179.0 * n5 / 168.0 +
    6601661.0 * n6 / 7257600.0
  let a5 = 34729.0 * n5 / 80640.0 - 3418889.0 * n6 / 1995840.0
  let a6 = 212378941.0 * n6 / 319334400.0

  let b1 = n / 2.0 -
    2.0 * n2 / 3.0 +
    37.0 * n3 / 96.0 -
    n4 / 360.0 -
    81.0 * n5 / 512.0 +
    96199.0 * n6 / 604800.0
  let b2 = n2 / 48.0 +
    n3 / 15.0 -
    437.0 * n4 / 1440.0 +
    46.0 * n5 / 105.0 -
    1118711.0 * n6 / 3870720.0
  let b3 = 17.0 * n3 / 480.0 -
    37.0 * n4 / 840.0 -
    209.0 * n5 / 4480.0 +
    5569.0 * n6 / 90720.0
  let b4 = 4397.0 * n4 / 161280.0 -
    11.0 * n5 / 504.0 -
    830251.0 * n6 / 7257600.0
  let b5 = 4583.0 * n5 / 161280.0 - 108847.0 * n6 / 3991680.0
  let b6 = 20648693.0 * n6 / 638668800.0

  // Origin meridian arc offset Zb = y_0 - Qn * xi(lat_0, 0)
  let lat_0 = @types.deg_to_rad(params.lat_0)
  let xi_0 = if lat_0 == 0.0 {
    0.0
  } else {
    let xip_0 = if (@types.HALF_PI - lat_0.abs()).abs() < 1.0e-12 {
      if lat_0 >= 0.0 {
        @types.HALF_PI
      } else {
        -@types.HALF_PI
      }
    } else {
      let taup_0 = tmerc_taup_from_tau(@math.tan(lat_0), e)
      @math.atan2(taup_0, 1.0)
    }
    xip_0 +
    a1 * @math.sin(2.0 * xip_0) +
    a2 * @math.sin(4.0 * xip_0) +
    a3 * @math.sin(6.0 * xip_0) +
    a4 * @math.sin(8.0 * xip_0) +
    a5 * @math.sin(10.0 * xip_0) +
    a6 * @math.sin(12.0 * xip_0)
  }
  let zb = params.y_0 - qn * xi_0
  {
    e,
    e2,
    qn,
    zb,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
    a1,
    a2,
    a3,
    a4,
    a5,
    a6,
    b1,
    b2,
    b3,
    b4,
    b5,
    b6,
  }
}

///|
pub fn TmercProj::forward(
  self : TmercProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  if lat_rad.abs() > @types.HALF_PI + 1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "tmerc latitude must be within [-90, 90] degrees",
    )
  }
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let cos_dlon = @math.cos(dlon)
  let sin_dlon = @math.sin(dlon)
  let (xip, etap) = if (@types.HALF_PI - lat_rad.abs()).abs() < 1.0e-12 {
    let sign = if lat_rad >= 0.0 { 1.0 } else { -1.0 }
    (sign * @types.HALF_PI, 0.0)
  } else {
    let taup = tmerc_taup_from_tau(@math.tan(lat_rad), self.e)
    let xip = @math.atan2(taup, cos_dlon)
    let denom = @math.hypot(taup, cos_dlon)
    if denom < 1.0e-15 {
      raise @types.ProjError::OutOfDomain(
        "tmerc singularity at equatorial point 90 degrees from central meridian",
      )
    }
    let etap = @math.asinh(sin_dlon / denom)
    (xip, etap)
  }

  let xi = xip +
    self.a1 * @math.sin(2.0 * xip) * @math.cosh(2.0 * etap) +
    self.a2 * @math.sin(4.0 * xip) * @math.cosh(4.0 * etap) +
    self.a3 * @math.sin(6.0 * xip) * @math.cosh(6.0 * etap) +
    self.a4 * @math.sin(8.0 * xip) * @math.cosh(8.0 * etap) +
    self.a5 * @math.sin(10.0 * xip) * @math.cosh(10.0 * etap) +
    self.a6 * @math.sin(12.0 * xip) * @math.cosh(12.0 * etap)
  let eta = etap +
    self.a1 * @math.cos(2.0 * xip) * @math.sinh(2.0 * etap) +
    self.a2 * @math.cos(4.0 * xip) * @math.sinh(4.0 * etap) +
    self.a3 * @math.cos(6.0 * xip) * @math.sinh(6.0 * etap) +
    self.a4 * @math.cos(8.0 * xip) * @math.sinh(8.0 * etap) +
    self.a5 * @math.cos(10.0 * xip) * @math.sinh(10.0 * etap) +
    self.a6 * @math.cos(12.0 * xip) * @math.sinh(12.0 * etap)

  let x_m = self.x_0 + self.qn * eta
  let y_m = self.zb + self.qn * xi
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn TmercProj::inverse(
  self : TmercProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter
  let y_m = y * self.to_meter
  let xi = (y_m - self.zb) / self.qn
  let eta = (x_m - self.x_0) / self.qn
  if xi.is_nan() ||
    xi.is_inf() ||
    eta.is_nan() ||
    eta.is_inf() ||
    eta.abs() > 3.5 ||
    xi.abs() > 3.5 {
    raise @types.ProjError::OutOfDomain(
      "tmerc inverse point outside valid strip",
    )
  }

  let xip = xi -
    self.b1 * @math.sin(2.0 * xi) * @math.cosh(2.0 * eta) -
    self.b2 * @math.sin(4.0 * xi) * @math.cosh(4.0 * eta) -
    self.b3 * @math.sin(6.0 * xi) * @math.cosh(6.0 * eta) -
    self.b4 * @math.sin(8.0 * xi) * @math.cosh(8.0 * eta) -
    self.b5 * @math.sin(10.0 * xi) * @math.cosh(10.0 * eta) -
    self.b6 * @math.sin(12.0 * xi) * @math.cosh(12.0 * eta)
  let etap = eta -
    self.b1 * @math.cos(2.0 * xi) * @math.sinh(2.0 * eta) -
    self.b2 * @math.cos(4.0 * xi) * @math.sinh(4.0 * eta) -
    self.b3 * @math.cos(6.0 * xi) * @math.sinh(6.0 * eta) -
    self.b4 * @math.cos(8.0 * xi) * @math.sinh(8.0 * eta) -
    self.b5 * @math.cos(10.0 * xi) * @math.sinh(10.0 * eta) -
    self.b6 * @math.cos(12.0 * xi) * @math.sinh(12.0 * eta)

  let sin_xip = @math.sin(xip)
  let cos_xip = @math.cos(xip)
  let sinh_etap = @math.sinh(etap)
  let dlon = @math.atan2(sinh_etap, cos_xip)
  let raw_lon = self.lon_0 + dlon
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }

  let denom = @math.hypot(sinh_etap, cos_xip)
  let lat = if denom < 1.0e-15 {
    if sin_xip >= 0.0 {
      @types.HALF_PI
    } else {
      -@types.HALF_PI
    }
  } else {
    let taup = sin_xip / denom
    let tau = tmerc_tau_from_taup(taup, self.e, self.e2)
    @math.atan(tau)
  }
  @types.Coord2D::new(lon, lat)
}
