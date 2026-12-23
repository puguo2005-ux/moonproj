///|
/// Aspect mode for azimuthal projections (North Polar, South Polar, or Oblique/Equatorial).
#derive(Debug, Eq)
pub(all) enum AzimuthalMode {
  NorthPole
  SouthPole
  Oblique
}

///|
fn detect_azimuthal_mode(lat_0_rad : Double) -> AzimuthalMode {
  if (@types.HALF_PI - lat_0_rad).abs() < 1.0e-10 {
    AzimuthalMode::NorthPole
  } else if (@types.HALF_PI + lat_0_rad).abs() < 1.0e-10 {
    AzimuthalMode::SouthPole
  } else {
    AzimuthalMode::Oblique
  }
}

///|
/// Lambert Azimuthal Equal Area (`laea`) supporting ellipsoidal & spherical datums
/// in North Polar, South Polar, and Oblique/Equatorial aspects (e.g. EPSG:3035).
#derive(Debug, Eq)
pub(all) struct LaeaProj {
  mode : AzimuthalMode
  a : Double
  e : Double
  one_minus_e2 : Double
  q_p : Double
  r_q : Double
  sin_b1 : Double
  cos_b1 : Double
  d : Double
  lon_0 : Double
  lat_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn LaeaProj::from_params(params : @parser.ProjParams) -> LaeaProj {
  let ellps = params.datum.ellipsoid
  let e2 = ellps.e2
  let e = e2.sqrt()
  let one_minus_e2 = 1.0 - e2
  let q_p = qsfn(1.0, e, one_minus_e2)
  let r_q = ellps.a * (0.5 * q_p).sqrt()
  let lat_0 = @types.deg_to_rad(params.lat_0)
  let mode = detect_azimuthal_mode(lat_0)
  let (sin_b1, cos_b1, d) = match mode {
    AzimuthalMode::Oblique => {
      let sin_b1 = clamp_unit(qsfn(@math.sin(lat_0), e, one_minus_e2) / q_p)
      let b1 = @math.asin(sin_b1)
      let cos_b1 = @math.cos(b1)
      let m1 = msfn(@math.sin(lat_0), @math.cos(lat_0), e2)
      let d = if e < 1.0e-10 { 1.0 } else { ellps.a * m1 / (r_q * cos_b1) }
      (sin_b1, cos_b1, d)
    }
    _ => (0.0, 1.0, 1.0)
  }
  {
    mode,
    a: ellps.a,
    e,
    one_minus_e2,
    q_p,
    r_q,
    sin_b1,
    cos_b1,
    d,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0,
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn LaeaProj::forward(
  self : LaeaProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let q = qsfn(@math.sin(lat_rad), self.e, self.one_minus_e2)
  let (x_m, y_m) = match self.mode {
    AzimuthalMode::NorthPole => {
      let dq = self.q_p - q
      let rho = self.a * (if dq < 0.0 { 0.0 } else { dq }).sqrt()
      (self.x_0 + rho * @math.sin(dlon), self.y_0 - rho * @math.cos(dlon))
    }
    AzimuthalMode::SouthPole => {
      let dq = self.q_p + q
      let rho = self.a * (if dq < 0.0 { 0.0 } else { dq }).sqrt()
      (self.x_0 + rho * @math.sin(dlon), self.y_0 + rho * @math.cos(dlon))
    }
    AzimuthalMode::Oblique => {
      let sin_b = clamp_unit(q / self.q_p)
      let b = @math.asin(sin_b)
      let cos_b = @math.cos(b)
      let denom = 1.0 +
        self.sin_b1 * sin_b +
        self.cos_b1 * cos_b * @math.cos(dlon)
      if denom < 1.0e-12 {
        raise @types.ProjError::OutOfDomain(
          "laea singularity at antipode of projection center",
        )
      }
      let big_b = self.r_q * (2.0 / denom).sqrt()
      let x = self.x_0 + big_b * self.d * cos_b * @math.sin(dlon)
      let y = self.y_0 +
        big_b /
        self.d *
        (self.cos_b1 * sin_b - self.sin_b1 * cos_b * @math.cos(dlon))
      (x, y)
    }
  }
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn LaeaProj::inverse(
  self : LaeaProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let (raw_lon, lat) = match self.mode {
    AzimuthalMode::NorthPole => {
      let rho = @math.hypot(x_m, y_m)
      if rho < 1.0e-12 {
        (self.lon_0, @types.HALF_PI)
      } else {
        let q = self.q_p - rho * rho / (self.a * self.a)
        let phi = phi_from_q(q, self.e, self.one_minus_e2, self.q_p)
        (self.lon_0 + @math.atan2(x_m, -y_m), phi)
      }
    }
    AzimuthalMode::SouthPole => {
      let rho = @math.hypot(x_m, y_m)
      if rho < 1.0e-12 {
        (self.lon_0, -@types.HALF_PI)
      } else {
        let q = -self.q_p + rho * rho / (self.a * self.a)
        let phi = phi_from_q(q, self.e, self.one_minus_e2, self.q_p)
        (self.lon_0 + @math.atan2(x_m, y_m), phi)
      }
    }
    AzimuthalMode::Oblique => {
      let x_r = x_m / self.d
      let y_r = y_m * self.d
      let rho = @math.hypot(x_r, y_r)
      if rho < 1.0e-12 {
        (self.lon_0, self.lat_0)
      } else {
        let ratio = rho / (2.0 * self.r_q)
        if ratio > 1.0 + 1.0e-10 {
          raise @types.ProjError::OutOfDomain(
            "laea inverse point lies outside projection disk",
          )
        }
        let ce = 2.0 * @math.asin(clamp_unit(ratio))
        let sin_ce = @math.sin(ce)
        let cos_ce = @math.cos(ce)
        let sin_b = clamp_unit(
          cos_ce * self.sin_b1 + y_r * sin_ce * self.cos_b1 / rho,
        )
        let q = self.q_p * sin_b
        let phi = phi_from_q(q, self.e, self.one_minus_e2, self.q_p)
        let dlon = @math.atan2(
          x_r * sin_ce,
          rho * self.cos_b1 * cos_ce - y_r * self.sin_b1 * sin_ce,
        )
        (self.lon_0 + dlon, phi)
      }
    }
  }
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Polar & Oblique Stereographic projection (`stere`), supporting UPS North/South
/// (`EPSG:32661`/`32761`), Arctic/Antarctic (`EPSG:3413`/`3031`/`3995`), and oblique grids.
#derive(Debug, Eq)
pub(all) struct StereProj {
  mode : AzimuthalMode
  e : Double
  ak : Double
  sin_chi0 : Double
  cos_chi0 : Double
  lon_0 : Double
  lat_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
fn conformal_lat(phi : Double, e : Double) -> Double {
  if e < 1.0e-10 {
    return phi
  }
  @types.HALF_PI - 2.0 * @math.atan(tsfn(phi, @math.sin(phi), e))
}

///|
pub fn StereProj::from_params(
  params : @parser.ProjParams,
) -> StereProj raise @types.ProjError {
  let ellps = params.datum.ellipsoid
  let e2 = ellps.e2
  let e = e2.sqrt()
  let lat_0 = @types.deg_to_rad(params.lat_0)
  let mode = detect_azimuthal_mode(lat_0)
  let (ak, sin_chi0, cos_chi0) = match mode {
    AzimuthalMode::NorthPole | AzimuthalMode::SouthPole => {
      let ak = match params.lat_ts {
        Some(ts_deg) if ts_deg.abs() < 89.9999 => {
          let phi_ts = @types.deg_to_rad(ts_deg.abs())
          let mc = msfn(@math.sin(phi_ts), @math.cos(phi_ts), e2)
          let tc = tsfn(phi_ts, @math.sin(phi_ts), e)
          ellps.a * mc / tc
        }
        _ => {
          let ef = if e < 1.0e-10 {
            1.0
          } else {
            (@math.pow(1.0 + e, 1.0 + e) * @math.pow(1.0 - e, 1.0 - e)).sqrt()
          }
          2.0 * ellps.a * params.k_0 / ef
        }
      }
      (ak, 0.0, 1.0)
    }
    AzimuthalMode::Oblique => {
      let chi0 = conformal_lat(lat_0, e)
      let sin_chi0 = @math.sin(chi0)
      let cos_chi0 = @math.cos(chi0)
      if cos_chi0.abs() < 1.0e-12 {
        raise @types.ProjError::InvalidParameter(
          "stere oblique mode cannot have cos(chi_0) == 0",
        )
      }
      let m1 = msfn(@math.sin(lat_0), @math.cos(lat_0), e2)
      let ak = 2.0 * ellps.a * params.k_0 * m1 / cos_chi0
      (ak, sin_chi0, cos_chi0)
    }
  }
  {
    mode,
    e,
    ak,
    sin_chi0,
    cos_chi0,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0,
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn StereProj::forward(
  self : StereProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let (x_m, y_m) = match self.mode {
    AzimuthalMode::NorthPole => {
      if lat_rad <= -@types.HALF_PI + 1.0e-10 {
        raise @types.ProjError::OutOfDomain(
          "North Polar Stereographic undefined at South Pole",
        )
      }
      let rho = self.ak * tsfn(lat_rad, @math.sin(lat_rad), self.e)
      (self.x_0 + rho * @math.sin(dlon), self.y_0 - rho * @math.cos(dlon))
    }
    AzimuthalMode::SouthPole => {
      if lat_rad >= @types.HALF_PI - 1.0e-10 {
        raise @types.ProjError::OutOfDomain(
          "South Polar Stereographic undefined at North Pole",
        )
      }
      let s_lat = -lat_rad
      let rho = self.ak * tsfn(s_lat, @math.sin(s_lat), self.e)
      (self.x_0 + rho * @math.sin(dlon), self.y_0 + rho * @math.cos(dlon))
    }
    AzimuthalMode::Oblique => {
      let chi = conformal_lat(lat_rad, self.e)
      let sin_chi = @math.sin(chi)
      let cos_chi = @math.cos(chi)
      let denom = 1.0 +
        self.sin_chi0 * sin_chi +
        self.cos_chi0 * cos_chi * @math.cos(dlon)
      if denom < 1.0e-12 {
        raise @types.ProjError::OutOfDomain(
          "stere singularity at antipode of projection center",
        )
      }
      let x = self.x_0 + self.ak * cos_chi * @math.sin(dlon) / denom
      let y = self.y_0 +
        self.ak *
        (self.cos_chi0 * sin_chi - self.sin_chi0 * cos_chi * @math.cos(dlon)) /
        denom
      (x, y)
    }
  }
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn StereProj::inverse(
  self : StereProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let (raw_lon, lat) = match self.mode {
    AzimuthalMode::NorthPole => {
      let rho = @math.hypot(x_m, y_m)
      if rho < 1.0e-12 {
        (self.lon_0, @types.HALF_PI)
      } else {
        let phi = phi2(rho / self.ak, self.e)
        (self.lon_0 + @math.atan2(x_m, -y_m), phi)
      }
    }
    AzimuthalMode::SouthPole => {
      let rho = @math.hypot(x_m, y_m)
      if rho < 1.0e-12 {
        (self.lon_0, -@types.HALF_PI)
      } else {
        let phi = -phi2(rho / self.ak, self.e)
        (self.lon_0 + @math.atan2(x_m, y_m), phi)
      }
    }
    AzimuthalMode::Oblique => {
      let rho = @math.hypot(x_m, y_m)
      if rho < 1.0e-12 {
        (self.lon_0, self.lat_0)
      } else {
        let ce = 2.0 * @math.atan(rho / self.ak)
        let sin_ce = @math.sin(ce)
        let cos_ce = @math.cos(ce)
        let chi = @math.asin(
          clamp_unit(
            cos_ce * self.sin_chi0 + y_m * sin_ce * self.cos_chi0 / rho,
          ),
        )
        let dlon = @math.atan2(
          x_m * sin_ce,
          rho * self.cos_chi0 * cos_ce - y_m * self.sin_chi0 * sin_ce,
        )
        let phi = if self.e < 1.0e-10 {
          chi
        } else {
          phi2(@math.tan(0.5 * (@types.HALF_PI - chi)), self.e)
        }
        (self.lon_0 + dlon, phi)
      }
    }
  }
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Azimuthal Equidistant projection (`aeqd`) preserving true distances and azimuths
/// from the center point `(lon_0, lat_0)`.
#derive(Debug, Eq)
pub(all) struct AeqdProj {
  a : Double
  lon_0 : Double
  lat_0 : Double
  sin_lat0 : Double
  cos_lat0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn AeqdProj::from_params(params : @parser.ProjParams) -> AeqdProj {
  let lat_0 = @types.deg_to_rad(params.lat_0)
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0,
    sin_lat0: @math.sin(lat_0),
    cos_lat0: @math.cos(lat_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn AeqdProj::forward(
  self : AeqdProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let sin_lat = @math.sin(lat_rad)
  let cos_lat = @math.cos(lat_rad)
  let cos_c = clamp_unit(
    self.sin_lat0 * sin_lat + self.cos_lat0 * cos_lat * @math.cos(dlon),
  )
  let c = @math.acos(cos_c)
  if c < 1.0e-12 {
    return @types.Coord2D::new(
      self.x_0 / self.to_meter,
      self.y_0 / self.to_meter,
    )
  }
  let sin_c = @math.sin(c)
  if sin_c.abs() < 1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "aeqd singularity at antipode of center point",
    )
  }
  let k = c / sin_c
  let x_m = self.x_0 + self.a * k * cos_lat * @math.sin(dlon)
  let y_m = self.y_0 +
    self.a *
    k *
    (self.cos_lat0 * sin_lat - self.sin_lat0 * cos_lat * @math.cos(dlon))
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn AeqdProj::inverse(
  self : AeqdProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let rho = @math.hypot(x_m, y_m)
  if rho < 1.0e-12 {
    return @types.Coord2D::new(self.lon_0, self.lat_0)
  }
  let c = rho / self.a
  if c > @types.PI + 1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "aeqd inverse point outside globe radius",
    )
  }
  let sin_c = @math.sin(c)
  let cos_c = @math.cos(c)
  let lat = @math.asin(
    clamp_unit(cos_c * self.sin_lat0 + y_m * sin_c * self.cos_lat0 / rho),
  )
  let raw_lon = self.lon_0 +
    @math.atan2(
      x_m * sin_c,
      rho * self.cos_lat0 * cos_c - y_m * self.sin_lat0 * sin_c,
    )
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Orthographic projection (`ortho`) rendering an interactive 3D globe hemisphere view.
#derive(Debug, Eq)
pub(all) struct OrthoProj {
  a : Double
  lon_0 : Double
  lat_0 : Double
  sin_lat0 : Double
  cos_lat0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn OrthoProj::from_params(params : @parser.ProjParams) -> OrthoProj {
  let lat_0 = @types.deg_to_rad(params.lat_0)
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0,
    sin_lat0: @math.sin(lat_0),
    cos_lat0: @math.cos(lat_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn OrthoProj::forward(
  self : OrthoProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let sin_lat = @math.sin(lat_rad)
  let cos_lat = @math.cos(lat_rad)
  let cos_c = self.sin_lat0 * sin_lat +
    self.cos_lat0 * cos_lat * @math.cos(dlon)
  if cos_c < -1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "point lies on back hemisphere of orthographic globe",
    )
  }
  let x_m = self.x_0 + self.a * cos_lat * @math.sin(dlon)
  let y_m = self.y_0 +
    self.a *
    (self.cos_lat0 * sin_lat - self.sin_lat0 * cos_lat * @math.cos(dlon))
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn OrthoProj::inverse(
  self : OrthoProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let rho = @math.hypot(x_m, y_m)
  if rho < 1.0e-12 {
    return @types.Coord2D::new(self.lon_0, self.lat_0)
  }
  if rho > self.a + 1.0e-6 {
    raise @types.ProjError::OutOfDomain(
      "point lies outside orthographic globe disk",
    )
  }
  let c = @math.asin(clamp_unit(rho / self.a))
  let sin_c = @math.sin(c)
  let cos_c = @math.cos(c)
  let lat = @math.asin(
    clamp_unit(cos_c * self.sin_lat0 + y_m * sin_c * self.cos_lat0 / rho),
  )
  let raw_lon = self.lon_0 +
    @math.atan2(
      x_m * sin_c,
      rho * self.cos_lat0 * cos_c - y_m * self.sin_lat0 * sin_c,
    )
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}

///|
/// Gnomonic projection (`gnom`) mapping all great circles to straight lines.
#derive(Debug, Eq)
pub(all) struct GnomProj {
  a : Double
  lon_0 : Double
  lat_0 : Double
  sin_lat0 : Double
  cos_lat0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn GnomProj::from_params(params : @parser.ProjParams) -> GnomProj {
  let lat_0 = @types.deg_to_rad(params.lat_0)
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0,
    sin_lat0: @math.sin(lat_0),
    cos_lat0: @math.cos(lat_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn GnomProj::forward(
  self : GnomProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let sin_lat = @math.sin(lat_rad)
  let cos_lat = @math.cos(lat_rad)
  let cos_c = self.sin_lat0 * sin_lat +
    self.cos_lat0 * cos_lat * @math.cos(dlon)
  if cos_c <= 1.0e-6 {
    raise @types.ProjError::OutOfDomain(
      "gnomonic projection requires point strictly within 90 degrees of center",
    )
  }
  let k = 1.0 / cos_c
  let x_m = self.x_0 + self.a * k * cos_lat * @math.sin(dlon)
  let y_m = self.y_0 +
    self.a *
    k *
    (self.cos_lat0 * sin_lat - self.sin_lat0 * cos_lat * @math.cos(dlon))
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn GnomProj::inverse(
  self : GnomProj,
  x : Double,
  y : Double,
) -> @types.Coord2D {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let rho = @math.hypot(x_m, y_m)
  if rho < 1.0e-12 {
    return @types.Coord2D::new(self.lon_0, self.lat_0)
  }
  let c = @math.atan(rho / self.a)
  let sin_c = @math.sin(c)
  let cos_c = @math.cos(c)
  let lat = @math.asin(
    clamp_unit(cos_c * self.sin_lat0 + y_m * sin_c * self.cos_lat0 / rho),
  )
  let raw_lon = self.lon_0 +
    @math.atan2(
      x_m * sin_c,
      rho * self.cos_lat0 * cos_c - y_m * self.sin_lat0 * sin_c,
    )
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  @types.Coord2D::new(lon, lat)
}
