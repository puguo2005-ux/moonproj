///|
/// Convert geodetic coordinates (radians, height in meters) to geocentric ECEF (meters).
pub fn geodetic_to_ecef(
  lon_rad : Double,
  lat_rad : Double,
  h : Double,
  ellps : @types.Ellipsoid,
) -> @types.Coord3D {
  let sin_lat = @math.sin(lat_rad)
  let cos_lat = @math.cos(lat_rad)
  let sin_lon = @math.sin(lon_rad)
  let cos_lon = @math.cos(lon_rad)
  let n = ellps.a / (1.0 - ellps.e2 * sin_lat * sin_lat).sqrt()
  let x = (n + h) * cos_lat * cos_lon
  let y = (n + h) * cos_lat * sin_lon
  let z = (n * (1.0 - ellps.e2) + h) * sin_lat
  @types.Coord3D::new(x, y, z)
}

///|
/// Convert geodetic coordinates (degrees, height in meters) to geocentric ECEF (meters).
pub fn geodetic_to_ecef_deg(
  lon_deg : Double,
  lat_deg : Double,
  h : Double,
  ellps : @types.Ellipsoid,
) -> @types.Coord3D {
  geodetic_to_ecef(
    @types.deg_to_rad(lon_deg),
    @types.deg_to_rad(lat_deg),
    h,
    ellps,
  )
}

///|
/// Convert geocentric ECEF (meters) to geodetic coordinates `(lon_rad, lat_rad, h_m)`
/// using Bowring's initial approximation followed by fixed-point refinement.
pub fn ecef_to_geodetic(
  ecef : @types.Coord3D,
  ellps : @types.Ellipsoid,
) -> @types.Coord3D {
  let p = (ecef.x * ecef.x + ecef.y * ecef.y).sqrt()
  if p < 1.0e-12 {
    let lat = if ecef.z >= 0.0 { @types.HALF_PI } else { -@types.HALF_PI }
    let h = ecef.z.abs() - ellps.b
    return @types.Coord3D::new(0.0, lat, h)
  }
  let lon = @math.atan2(ecef.y, ecef.x)
  let theta = @math.atan2(ecef.z * ellps.a, p * ellps.b)
  let sin_t = @math.sin(theta)
  let cos_t = @math.cos(theta)
  let mut lat = @math.atan2(
    ecef.z + ellps.ep2 * ellps.b * sin_t * sin_t * sin_t,
    p - ellps.e2 * ellps.a * cos_t * cos_t * cos_t,
  )
  for _i = 0; _i < 10; _i = _i + 1 {
    let sin_lat = @math.sin(lat)
    let n = ellps.a / (1.0 - ellps.e2 * sin_lat * sin_lat).sqrt()
    let next_lat = @math.atan2(ecef.z + ellps.e2 * n * sin_lat, p)
    if (next_lat - lat).abs() < 1.0e-14 {
      lat = next_lat
      break
    }
    lat = next_lat
  }
  let sin_lat = @math.sin(lat)
  let cos_lat = @math.cos(lat)
  let n = ellps.a / (1.0 - ellps.e2 * sin_lat * sin_lat).sqrt()
  let h = if cos_lat.abs() > 1.0e-10 {
    p / cos_lat - n
  } else {
    ecef.z / sin_lat - n * (1.0 - ellps.e2)
  }
  @types.Coord3D::new(lon, lat, h)
}

///|
/// Convert geocentric ECEF (meters) to geodetic coordinates `(lon_deg, lat_deg, h_m)`.
pub fn ecef_to_geodetic_deg(
  ecef : @types.Coord3D,
  ellps : @types.Ellipsoid,
) -> @types.Coord3D {
  let g = ecef_to_geodetic(ecef, ellps)
  @types.Coord3D::new(@types.rad_to_deg(g.x), @types.rad_to_deg(g.y), g.z)
}

///|
/// Apply Helmert (Position Vector / PROJ `+towgs84`) shift: local datum ECEF -> WGS84 ECEF.
pub fn apply_helmert_to_wgs84(
  ecef : @types.Coord3D,
  shift : @types.DatumShift,
) -> @types.Coord3D {
  match shift {
    @types.DatumShift::Identity => ecef
    @types.DatumShift::ThreeParam(dx, dy, dz) =>
      @types.Coord3D::new(ecef.x + dx, ecef.y + dy, ecef.z + dz)
    @types.DatumShift::SevenParam(dx, dy, dz, rx, ry, rz, ds) => {
      let rx_r = rx * @types.ARCSEC_TO_RAD
      let ry_r = ry * @types.ARCSEC_TO_RAD
      let rz_r = rz * @types.ARCSEC_TO_RAD
      let m = 1.0 + ds * 1.0e-6
      let x = m * (ecef.x - rz_r * ecef.y + ry_r * ecef.z) + dx
      let y = m * (rz_r * ecef.x + ecef.y - rx_r * ecef.z) + dy
      let z = m * (-ry_r * ecef.x + rx_r * ecef.y + ecef.z) + dz
      @types.Coord3D::new(x, y, z)
    }
  }
}

///|
/// Apply exact algebraic inverse of the Helmert transform: WGS84 ECEF -> local datum ECEF.
pub fn apply_helmert_from_wgs84(
  ecef : @types.Coord3D,
  shift : @types.DatumShift,
) -> @types.Coord3D {
  match shift {
    @types.DatumShift::Identity => ecef
    @types.DatumShift::ThreeParam(dx, dy, dz) =>
      @types.Coord3D::new(ecef.x - dx, ecef.y - dy, ecef.z - dz)
    @types.DatumShift::SevenParam(dx, dy, dz, rx, ry, rz, ds) => {
      let rx_r = rx * @types.ARCSEC_TO_RAD
      let ry_r = ry * @types.ARCSEC_TO_RAD
      let rz_r = rz * @types.ARCSEC_TO_RAD
      let m = 1.0 + ds * 1.0e-6
      let u = (ecef.x - dx) / m
      let v = (ecef.y - dy) / m
      let w = (ecef.z - dz) / m
      let det = 1.0 + rx_r * rx_r + ry_r * ry_r + rz_r * rz_r
      let x = (
          (1.0 + rx_r * rx_r) * u +
          (rx_r * ry_r + rz_r) * v +
          (rx_r * rz_r - ry_r) * w
        ) /
        det
      let y = (
          (rx_r * ry_r - rz_r) * u +
          (1.0 + ry_r * ry_r) * v +
          (ry_r * rz_r + rx_r) * w
        ) /
        det
      let z = (
          (rx_r * rz_r + ry_r) * u +
          (ry_r * rz_r - rx_r) * v +
          (1.0 + rz_r * rz_r) * w
        ) /
        det
      @types.Coord3D::new(x, y, z)
    }
  }
}

///|
/// Transform geodetic coordinates `(lon_deg, lat_deg, h_m)` between two datums via WGS84 ECEF hub.
pub fn transform_datum_deg(
  lon_deg : Double,
  lat_deg : Double,
  h : Double,
  from_datum : @types.Datum,
  to_datum : @types.Datum,
) -> @types.Coord3D {
  if from_datum == to_datum {
    return @types.Coord3D::new(lon_deg, lat_deg, h)
  }
  let ecef_src = geodetic_to_ecef_deg(lon_deg, lat_deg, h, from_datum.ellipsoid)
  let ecef_wgs84 = apply_helmert_to_wgs84(ecef_src, from_datum.shift)
  let ecef_dst = apply_helmert_from_wgs84(ecef_wgs84, to_datum.shift)
  ecef_to_geodetic_deg(ecef_dst, to_datum.ellipsoid)
}
