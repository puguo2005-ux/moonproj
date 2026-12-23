///|
#derive(Debug, Eq)
pub(all) struct LongLatProj {
  over : Bool
}

///|
pub fn LongLatProj::from_params(params : @parser.ProjParams) -> LongLatProj {
  { over: params.over, }
}

///|
pub fn LongLatProj::forward(
  self : LongLatProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lon = if self.over { lon_rad } else { wrap_lon(lon_rad) }
  @types.Coord2D::new(lon, lat_rad)
}

///|
pub fn LongLatProj::inverse(
  self : LongLatProj,
  x : Double,
  y : Double,
) -> @types.Coord2D {
  let lon = if self.over { x } else { wrap_lon(x) }
  @types.Coord2D::new(lon, y)
}

///|
/// Mercator projection supporting both spherical (EPSG:3857 WebMercator)
/// and ellipsoidal (EPSG:3395 World Mercator) forms, with optional `+lat_ts`.
#derive(Debug, Eq)
pub(all) struct MercatorProj {
  a : Double
  e : Double
  k : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn MercatorProj::from_params(
  params : @parser.ProjParams,
) -> MercatorProj raise @types.ProjError {
  let ellps = params.datum.ellipsoid
  let e = ellps.e2.sqrt()
  let k = match params.lat_ts {
    Some(ts_deg) if ts_deg != 0.0 => {
      let phi_ts = @types.deg_to_rad(ts_deg)
      if phi_ts.abs() >= @types.HALF_PI - 1.0e-10 {
        raise @types.ProjError::InvalidParameter(
          "merc +lat_ts must be strictly between -90 and 90",
        )
      }
      if e < 1.0e-10 {
        @math.cos(phi_ts)
      } else {
        msfn(@math.sin(phi_ts), @math.cos(phi_ts), ellps.e2)
      }
    }
    _ => params.k_0
  }
  {
    a: ellps.a,
    e,
    k,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn MercatorProj::forward(
  self : MercatorProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D raise @types.ProjError {
  if lat_rad.abs() >= @types.HALF_PI - 1.0e-10 {
    raise @types.ProjError::OutOfDomain(
      "Mercator latitude must be strictly inside (-90, 90) degrees",
    )
  }
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let ak = self.a * self.k
  let x_m = ak * dlon + self.x_0
  let y_m = if self.e < 1.0e-10 {
    ak * @math.ln(@math.tan(0.5 * (@types.HALF_PI + lat_rad))) + self.y_0
  } else {
    -ak * @math.ln(tsfn(lat_rad, @math.sin(lat_rad), self.e)) + self.y_0
  }
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn MercatorProj::inverse(
  self : MercatorProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let ak = self.a * self.k
  let raw_lon = self.lon_0 + x_m / ak
  let lon = if self.over { raw_lon } else { wrap_lon(raw_lon) }
  let lat = if self.e < 1.0e-10 {
    @types.HALF_PI - 2.0 * @math.atan(@math.exp(-y_m / ak))
  } else {
    phi2(@math.exp(-y_m / ak), self.e)
  }
  @types.Coord2D::new(lon, lat)
}

///|
/// Equirectangular / Equidistant Cylindrical projection (`eqc`, e.g. EPSG:4087).
#derive(Debug, Eq)
pub(all) struct EquirectangularProj {
  a : Double
  rc : Double
  lon_0 : Double
  lat_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn EquirectangularProj::from_params(
  params : @parser.ProjParams,
) -> EquirectangularProj raise @types.ProjError {
  let phi_ts = match params.lat_ts {
    Some(ts_deg) => @types.deg_to_rad(ts_deg)
    None => 0.0
  }
  let rc = @math.cos(phi_ts)
  if rc.abs() < 1.0e-10 {
    raise @types.ProjError::InvalidParameter(
      "eqc +lat_ts must not be +/-90 degrees",
    )
  }
  {
    a: params.datum.ellipsoid.a,
    rc,
    lon_0: @types.deg_to_rad(params.lon_0),
    lat_0: @types.deg_to_rad(params.lat_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
    over: params.over,
  }
}

///|
pub fn EquirectangularProj::forward(
  self : EquirectangularProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let dlon = if self.over {
    lon_rad - self.lon_0
  } else {
    wrap_lon(lon_rad - self.lon_0)
  }
  let x_m = self.a * self.rc * dlon + self.x_0
  let y_m = self.a * (lat_rad - self.lat_0) + self.y_0
  @types.Coord2D::new(x_m / self.to_meter, y_m / self.to_meter)
}

///|
pub fn EquirectangularProj::inverse(
  self : EquirectangularProj,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x_m = x * self.to_meter - self.x_0
  let y_m = y * self.to_meter - self.y_0
  let dlon = x_m / (self.a * self.rc)
  let lat = self.lat_0 + y_m / self.a
  if lat.is_nan() || lat.is_inf() || lat.abs() > @types.HALF_PI + 1.0e-7 {
    raise @types.ProjError::OutOfDomain(
      "eqc inverse latitude outside [-90, 90]",
    )
  }
  if dlon.is_nan() || dlon.is_inf() {
    raise @types.ProjError::OutOfDomain("eqc inverse longitude non-finite")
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
