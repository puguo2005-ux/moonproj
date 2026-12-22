///|
pub const PI : Double = 3.14159265358979323846

///|
pub const HALF_PI : Double = 1.57079632679489661923

///|
pub const TWO_PI : Double = 6.28318530717958647692

///|
pub const DEG_TO_RAD : Double = 0.0174532925199432957692

///|
pub const RAD_TO_DEG : Double = 57.2957795130823208768

///|
pub const ARCSEC_TO_RAD : Double = 0.0000048481368110953599359

///|
pub fn deg_to_rad(deg : Double) -> Double {
  deg * DEG_TO_RAD
}

///|
pub fn rad_to_deg(rad : Double) -> Double {
  rad * RAD_TO_DEG
}

///|
#derive(Debug, Eq)
pub(all) suberror ProjError {
  InvalidParameter(String)
  UnsupportedProjection(String)
  UnsupportedEpsg(Int32)
  ParseError(String)
  OutOfDomain(String)
  ConvergenceError(String)
}

///|
pub impl Show for ProjError with fn output(self, logger) {
  match self {
    InvalidParameter(msg) => logger.write_string("InvalidParameter: \{msg}")
    UnsupportedProjection(name) =>
      logger.write_string("UnsupportedProjection: \{name}")
    UnsupportedEpsg(code) =>
      logger.write_string("UnsupportedEpsg: EPSG:\{code}")
    ParseError(msg) => logger.write_string("ParseError: \{msg}")
    OutOfDomain(msg) => logger.write_string("OutOfDomain: \{msg}")
    ConvergenceError(msg) => logger.write_string("ConvergenceError: \{msg}")
  }
}

///|
#derive(Debug, Eq)
pub(all) struct Coord2D {
  x : Double
  y : Double
}

///|
pub fn Coord2D::new(x : Double, y : Double) -> Coord2D {
  { x, y, }
}

///|
#derive(Debug, Eq)
pub(all) struct Coord3D {
  x : Double
  y : Double
  z : Double
}

///|
pub fn Coord3D::new(x : Double, y : Double, z : Double) -> Coord3D {
  { x, y, z, }
}

///|
/// Reference ellipsoid parameters.
/// - `a`: semi-major axis (meters)
/// - `b`: semi-minor axis (meters)
/// - `f`: flattening `(a - b) / a`
/// - `rf`: inverse flattening `1 / f` (0.0 for exact sphere)
/// - `e2`: first eccentricity squared `(a^2 - b^2) / a^2`
/// - `ep2`: second eccentricity squared `(a^2 - b^2) / b^2`
#derive(Debug, Eq)
pub(all) struct Ellipsoid {
  name : String
  a : Double
  b : Double
  f : Double
  rf : Double
  e2 : Double
  ep2 : Double
}

///|
pub fn Ellipsoid::from_a_rf(
  name : String,
  a : Double,
  rf : Double,
) -> Ellipsoid raise ProjError {
  if a <= 0.0 {
    raise ProjError::InvalidParameter("semi-major axis `a` must be positive")
  }
  if rf == 0.0 {
    return { name, a, b: a, f: 0.0, rf: 0.0, e2: 0.0, ep2: 0.0, }
  }
  if rf <= 1.0 {
    raise ProjError::InvalidParameter(
      "inverse flattening `rf` must be > 1.0 or 0.0 for sphere",
    )
  }
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name, a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::from_a_b(
  name : String,
  a : Double,
  b : Double,
) -> Ellipsoid raise ProjError {
  if a <= 0.0 || b <= 0.0 || b > a {
    raise ProjError::InvalidParameter("require 0 < b <= a")
  }
  let f = (a - b) / a
  let rf = if f == 0.0 { 0.0 } else { 1.0 / f }
  let e2 = f * (2.0 - f)
  let ep2 = if e2 == 0.0 { 0.0 } else { e2 / (1.0 - e2) }
  { name, a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::wgs84() -> Ellipsoid {
  let a = 6378137.0
  let rf = 298.257223563
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name: "WGS84", a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::grs80() -> Ellipsoid {
  let a = 6378137.0
  let rf = 298.257222101
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name: "GRS80", a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::cgcs2000() -> Ellipsoid {
  let a = 6378137.0
  let rf = 298.257222101
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name: "CGCS2000", a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::krassovsky() -> Ellipsoid {
  let a = 6378245.0
  let rf = 298.3
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name: "Krassovsky", a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::iag75() -> Ellipsoid {
  let a = 6378140.0
  let rf = 298.257
  let f = 1.0 / rf
  let b = a * (1.0 - f)
  let e2 = f * (2.0 - f)
  let ep2 = e2 / (1.0 - e2)
  { name: "IAG75", a, b, f, rf, e2, ep2, }
}

///|
pub fn Ellipsoid::sphere(radius : Double) -> Ellipsoid {
  { name: "Sphere", a: radius, b: radius, f: 0.0, rf: 0.0, e2: 0.0, ep2: 0.0, }
}

///|
/// Datum shift parameters to WGS84 following PROJ `+towgs84` (Position Vector) convention:
/// - `dx, dy, dz` in meters
/// - `rx, ry, rz` in arc-seconds
/// - `ds` scale difference in ppm
#derive(Debug, Eq)
pub(all) enum DatumShift {
  Identity
  ThreeParam(Double, Double, Double)
  SevenParam(Double, Double, Double, Double, Double, Double, Double)
}

///|
#derive(Debug, Eq)
pub(all) struct Datum {
  name : String
  ellipsoid : Ellipsoid
  shift : DatumShift
}

///|
pub fn Datum::wgs84() -> Datum {
  { name: "WGS84", ellipsoid: Ellipsoid::wgs84(), shift: DatumShift::Identity, }
}

///|
pub fn Datum::cgcs2000() -> Datum {
  {
    name: "CGCS2000",
    ellipsoid: Ellipsoid::cgcs2000(),
    shift: DatumShift::Identity,
  }
}

///|
pub fn Datum::beijing54(shift : DatumShift) -> Datum {
  { name: "Beijing54", ellipsoid: Ellipsoid::krassovsky(), shift, }
}

///|
pub fn Datum::xian80(shift : DatumShift) -> Datum {
  { name: "Xian80", ellipsoid: Ellipsoid::iag75(), shift, }
}
