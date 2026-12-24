///|
/// Pure cartographic 3D unit-sphere vector used by 3-axis spherical rotation,
/// small-circle horizon clipping, and adaptive great-circle resampling.
#derive(Debug, Eq)
pub(all) struct Vec3 {
  x : Double
  y : Double
  z : Double
}

///|
pub fn Vec3::new(x : Double, y : Double, z : Double) -> Vec3 {
  { x, y, z, }
}

///|
pub fn Vec3::dot(self : Vec3, other : Vec3) -> Double {
  self.x * other.x + self.y * other.y + self.z * other.z
}

///|
pub fn Vec3::cross(self : Vec3, other : Vec3) -> Vec3 {
  {
    x: self.y * other.z - self.z * other.y,
    y: self.z * other.x - self.x * other.z,
    z: self.x * other.y - self.y * other.x,
  }
}

///|
pub fn Vec3::norm(self : Vec3) -> Double {
  (self.x * self.x + self.y * self.y + self.z * self.z).sqrt()
}

///|
pub fn Vec3::normalize(self : Vec3) -> Vec3 {
  let l = self.norm()
  if l < 1.0e-15 {
    { x: 1.0, y: 0.0, z: 0.0, }
  } else {
    { x: self.x / l, y: self.y / l, z: self.z / l, }
  }
}

///|
/// Clamp `v` into `[lo, hi]`.
pub fn clamp(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
/// O(1) angle wrapping into `(-180, 180]` degrees with NaN/Inf protection.
pub fn wrap_lon_deg(deg : Double) -> Double {
  if deg.is_nan() || deg.is_inf() {
    return 0.0
  }
  let r = deg - ((deg + 180.0) / 360.0).floor() * 360.0
  if r <= -180.0 {
    r + 360.0
  } else if r > 180.0 {
    r - 360.0
  } else {
    r
  }
}

///|
/// O(1) angle wrapping into `(-PI, PI]` radians with NaN/Inf protection.
pub fn wrap_lon_rad(rad : Double) -> Double {
  if rad.is_nan() || rad.is_inf() {
    return 0.0
  }
  let r = rad - ((rad + PI) / TWO_PI).floor() * TWO_PI
  if r <= -PI {
    r + TWO_PI
  } else if r > PI {
    r - TWO_PI
  } else {
    r
  }
}

///|
/// Convert geographic `(lon_deg, lat_deg)` into a unit-sphere 3D Cartesian vector.
pub fn lonlat_to_vec3(lon_deg : Double, lat_deg : Double) -> Vec3 {
  let lam = deg_to_rad(lon_deg)
  let phi = deg_to_rad(lat_deg)
  let cphi = @math.cos(phi)
  { x: cphi * @math.cos(lam), y: cphi * @math.sin(lam), z: @math.sin(phi), }
}

///|
/// Convert a unit-sphere 3D vector back to geographic `Coord2D(lon_deg, lat_deg)`.
pub fn vec3_to_lonlat(v : Vec3) -> Coord2D {
  let u = v.normalize()
  let lon = rad_to_deg(@math.atan2(u.y, u.x))
  let lat = rad_to_deg(@math.asin(clamp(u.z, -1.0, 1.0)))
  Coord2D::new(wrap_lon_deg(lon), lat)
}

///|
/// Exact great-circle spherical midpoint between two geographic `(lon_deg, lat_deg)` points.
pub fn great_circle_midpoint(a : Coord2D, b : Coord2D) -> Coord2D {
  let va = lonlat_to_vec3(a.x, a.y)
  let vb = lonlat_to_vec3(b.x, b.y)
  let sum = Vec3::new(va.x + vb.x, va.y + vb.y, va.z + vb.z)
  if sum.norm() < 1.0e-12 {
    // Antipodal fallback: bisect along meridian
    Coord2D::new(wrap_lon_deg(a.x + 90.0), 0.0)
  } else {
    vec3_to_lonlat(sum)
  }
}

///|
/// 2D bounding box `[min_x, min_y, max_x, max_y]`.
#derive(Debug, Eq)
pub(all) struct BBox {
  min_x : Double
  min_y : Double
  max_x : Double
  max_y : Double
}

///|
pub fn BBox::new(
  min_x : Double,
  min_y : Double,
  max_x : Double,
  max_y : Double,
) -> BBox {
  { min_x, min_y, max_x, max_y, }
}

///|
pub fn BBox::width(self : BBox) -> Double {
  self.max_x - self.min_x
}

///|
pub fn BBox::height(self : BBox) -> Double {
  self.max_y - self.min_y
}

///|
/// Strongly-typed cartographic projection parameters (supports 3-axis spherical rotation,
/// standard parallels, true-scale latitude, and reference ellipsoid — no PROJ-string parser duplication).
#derive(Debug, Eq)
pub(all) struct ProjParams {
  proj : String
  datum : Datum
  lon_0 : Double
  lat_0 : Double
  gamma : Double
  lat_1 : Double?
  lat_2 : Double?
  lat_ts : Double?
  k_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
  over : Bool
}

///|
pub fn ProjParams::new(
  proj : String,
  lon_0~ : Double = 0.0,
  lat_0~ : Double = 0.0,
  gamma~ : Double = 0.0,
  lat_1? : Double,
  lat_2? : Double,
  lat_ts? : Double,
  k_0~ : Double = 1.0,
  x_0~ : Double = 0.0,
  y_0~ : Double = 0.0,
  to_meter~ : Double = 1.0,
  over~ : Bool = false,
  datum~ : Datum = Datum::wgs84(),
) -> ProjParams {
  {
    proj,
    datum,
    lon_0,
    lat_0,
    gamma,
    lat_1,
    lat_2,
    lat_ts,
    k_0,
    x_0,
    y_0,
    to_meter,
    over,
  }
}

///|
/// Named multi-ring geographic feature (e.g., country or region) for cartographic rendering & auditing.
#derive(Debug, Eq)
pub(all) struct CartoFeature {
  id : String
  name : String
  rings : Array[Array[Coord2D]]
  fill_override : String?
}

///|
pub fn CartoFeature::new(
  id : String,
  name : String,
  rings : Array[Array[Coord2D]],
  fill_override? : String,
) -> CartoFeature {
  { id, name, rings, fill_override, }
}
