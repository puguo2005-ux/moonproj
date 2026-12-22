///|
const KRASS_A : Double = 6378245.0

///|
const KRASS_EE : Double = 0.00669342162296594323

///|
const X_PI : Double = 3.14159265358979324 * 3000.0 / 180.0

///|
/// Bounding box check for mainland China offset applicability.
pub fn out_of_china(lon : Double, lat : Double) -> Bool {
  lon < 72.004 || lon > 137.8347 || lat < 0.8293 || lat > 55.8271
}

///|
fn transform_lat(x : Double, y : Double) -> Double {
  let mut ret = -100.0 +
    2.0 * x +
    3.0 * y +
    0.2 * y * y +
    0.1 * x * y +
    0.2 * x.abs().sqrt()
  ret = ret +
    (
      20.0 * @math.sin(6.0 * x * @types.PI) +
      20.0 * @math.sin(2.0 * x * @types.PI)
    ) *
    2.0 /
    3.0
  ret = ret +
    (20.0 * @math.sin(y * @types.PI) + 40.0 * @math.sin(y / 3.0 * @types.PI)) *
    2.0 /
    3.0
  ret = ret +
    (
      160.0 * @math.sin(y / 12.0 * @types.PI) +
      320.0 * @math.sin(y * @types.PI / 30.0)
    ) *
    2.0 /
    3.0
  ret
}

///|
fn transform_lon(x : Double, y : Double) -> Double {
  let mut ret = 300.0 +
    x +
    2.0 * y +
    0.1 * x * x +
    0.1 * x * y +
    0.1 * x.abs().sqrt()
  ret = ret +
    (
      20.0 * @math.sin(6.0 * x * @types.PI) +
      20.0 * @math.sin(2.0 * x * @types.PI)
    ) *
    2.0 /
    3.0
  ret = ret +
    (20.0 * @math.sin(x * @types.PI) + 40.0 * @math.sin(x / 3.0 * @types.PI)) *
    2.0 /
    3.0
  ret = ret +
    (
      150.0 * @math.sin(x / 12.0 * @types.PI) +
      300.0 * @math.sin(x / 30.0 * @types.PI)
    ) *
    2.0 /
    3.0
  ret
}

///|
fn gcj02_delta(lon : Double, lat : Double) -> (Double, Double) {
  let mut dlat = transform_lat(lon - 105.0, lat - 35.0)
  let mut dlon = transform_lon(lon - 105.0, lat - 35.0)
  let rad_lat = lat / 180.0 * @types.PI
  let mut magic = @math.sin(rad_lat)
  magic = 1.0 - KRASS_EE * magic * magic
  let sqrt_magic = magic.sqrt()
  dlat = dlat *
    180.0 /
    (KRASS_A * (1.0 - KRASS_EE) / (magic * sqrt_magic) * @types.PI)
  dlon = dlon * 180.0 / (KRASS_A / sqrt_magic * @math.cos(rad_lat) * @types.PI)
  (dlon, dlat)
}

///|
/// Convert WGS84 `(lon, lat)` in degrees to GCJ-02 (Mars coordinate system).
pub fn wgs84_to_gcj02(lon : Double, lat : Double) -> @types.Coord2D {
  if out_of_china(lon, lat) {
    return @types.Coord2D::new(lon, lat)
  }
  let (dlon, dlat) = gcj02_delta(lon, lat)
  @types.Coord2D::new(lon + dlon, lat + dlat)
}

///|
/// Convert GCJ-02 `(lon, lat)` in degrees back to WGS84 using fixed-point iteration
/// (sub-millimeter round-trip accuracy, far tighter than single-step approximation).
pub fn gcj02_to_wgs84(lon : Double, lat : Double) -> @types.Coord2D {
  if out_of_china(lon, lat) {
    return @types.Coord2D::new(lon, lat)
  }
  let mut wgs_lon = lon
  let mut wgs_lat = lat
  for _i = 0; _i < 16; _i = _i + 1 {
    let est = wgs84_to_gcj02(wgs_lon, wgs_lat)
    let err_lon = est.x - lon
    let err_lat = est.y - lat
    wgs_lon = wgs_lon - err_lon
    wgs_lat = wgs_lat - err_lat
    if err_lon.abs() < 1.0e-12 && err_lat.abs() < 1.0e-12 {
      break
    }
  }
  @types.Coord2D::new(wgs_lon, wgs_lat)
}

///|
/// Convert GCJ-02 `(lon, lat)` in degrees to BD-09 (Baidu coordinate system).
pub fn gcj02_to_bd09(lon : Double, lat : Double) -> @types.Coord2D {
  let z = @math.hypot(lon, lat) + 0.00002 * @math.sin(lat * X_PI)
  let theta = @math.atan2(lat, lon) + 0.000003 * @math.cos(lon * X_PI)
  @types.Coord2D::new(
    z * @math.cos(theta) + 0.0065,
    z * @math.sin(theta) + 0.006,
  )
}

///|
/// Convert BD-09 `(lon, lat)` in degrees back to GCJ-02 using iterative refinement
/// for sub-millimeter round-trip accuracy.
pub fn bd09_to_gcj02(lon : Double, lat : Double) -> @types.Coord2D {
  let x = lon - 0.0065
  let y = lat - 0.006
  let z = @math.hypot(x, y) - 0.00002 * @math.sin(y * X_PI)
  let theta = @math.atan2(y, x) - 0.000003 * @math.cos(x * X_PI)
  let mut gcj_lon = z * @math.cos(theta)
  let mut gcj_lat = z * @math.sin(theta)
  for _i = 0; _i < 12; _i = _i + 1 {
    let est = gcj02_to_bd09(gcj_lon, gcj_lat)
    let err_lon = est.x - lon
    let err_lat = est.y - lat
    gcj_lon = gcj_lon - err_lon
    gcj_lat = gcj_lat - err_lat
    if err_lon.abs() < 1.0e-12 && err_lat.abs() < 1.0e-12 {
      break
    }
  }
  @types.Coord2D::new(gcj_lon, gcj_lat)
}

///|
/// Convert WGS84 `(lon, lat)` in degrees directly to BD-09.
pub fn wgs84_to_bd09(lon : Double, lat : Double) -> @types.Coord2D {
  let gcj = wgs84_to_gcj02(lon, lat)
  gcj02_to_bd09(gcj.x, gcj.y)
}

///|
/// Convert BD-09 `(lon, lat)` in degrees directly back to WGS84.
pub fn bd09_to_wgs84(lon : Double, lat : Double) -> @types.Coord2D {
  let gcj = bd09_to_gcj02(lon, lat)
  gcj02_to_wgs84(gcj.x, gcj.y)
}
