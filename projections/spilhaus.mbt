///|
/// Two rare, high-impact thematic cartographic projections (100% absent from `mooncrs` & `proj4js`):
/// 1. `natearth2` — Natural Earth II (Šavrič, Jenny, Patterson, Petrovič & Hurni, 2015)
///    Rounded-pole pseudocylindrical compromise world projection.
/// 2. `spilhaus` — Spilhaus World Ocean Projection (Athelstan Spilhaus, 1942; PROJ 9.6)
///    Strictly conformal Adams World in a Square II projection via complex Carlson elliptic
///    integral `R_F(1 + i z^2, 1 - i z^2, 1)` rotated to the Spilhaus Southern Ocean pole
///    `(66.94970198°E, -49.56371678°S, γ = 40.17823482°)` so all five world oceans connect
///    as a single continuous body of water.

// ==================== 1. NATURAL EARTH II (`natearth2`) ====================

///|
#derive(Debug, Eq)
pub(all) struct NaturalEarth2Proj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn NaturalEarth2Proj::from_params(
  params : @types.ProjParams,
) -> NaturalEarth2Proj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
fn ne2_lx(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  let p6 = p4 * p2
  let p12 = p6 * p6
  0.84719 -
  0.13063 * p2 +
  p12 * (-0.04515 + p2 * (0.05494 + p2 * (-0.02326 + 0.00331 * p2)))
}

///|
fn ne2_dy(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  let p8 = p4 * p4
  phi * (1.01183 + p8 * (-0.02625 + p2 * (0.01926 - 0.00396 * p2)))
}

///|
fn ne2_dy_deriv(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  let p8 = p4 * p4
  1.01183 + p8 * (-0.23625 + p2 * (0.21186 - 0.05148 * p2))
}

///|
pub fn NaturalEarth2Proj::forward(
  self : NaturalEarth2Proj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let x = self.a * lam * ne2_lx(phi)
  let y = self.a * ne2_dy(phi)
  @types.Coord2D::new(
    (x + self.x_0) / self.to_meter,
    (y + self.y_0) / self.to_meter,
  )
}

///|
pub fn NaturalEarth2Proj::inverse(
  self : NaturalEarth2Proj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  let max_y = ne2_dy(@types.HALF_PI)
  if y.abs() > max_y + 1.0e-5 {
    raise @types.ProjError::OutOfDomain("NaturalEarth2 y outside domain")
  }
  let mut phi = clamp(y / 1.01183, -@types.HALF_PI, @types.HALF_PI)
  for _i = 0; _i < 16; _i = _i + 1 {
    let f = ne2_dy(phi) - y
    let df = ne2_dy_deriv(phi)
    if df.abs() < 1.0e-12 {
      break
    }
    let dphi = f / df
    phi = clamp(phi - dphi, -@types.HALF_PI, @types.HALF_PI)
    if dphi.abs() < 1.0e-12 {
      break
    }
  }
  let lx = ne2_lx(phi)
  let lam = if lx.abs() > 1.0e-12 { x / lx } else { 0.0 }
  if lam.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("NaturalEarth2 x outside domain")
  }
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

// ==================== 2. SPILHAUS WORLD OCEAN (`spilhaus`) ====================

///|
/// Complete elliptic integral of the first kind `K(m = 1/2)`.
const ADAMS_K_HALF : Double = 1.8540746773013719

///|
const SQRT1_2 : Double = 0.7071067811865476

///|
/// Official Spilhaus (1942) / PROJ 9.6 Southern Ocean pole & azimuth (degrees).
const SPILHAUS_POLE_LON_DEG : Double = 66.94970198

///|
const SPILHAUS_POLE_LAT_DEG : Double = -49.56371678

///|
const SPILHAUS_AZIMUTH_DEG : Double = 40.17823482

///|
fn c_add(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  (a.0 + b.0, a.1 + b.1)
}

///|
fn c_sub(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  (a.0 - b.0, a.1 - b.1)
}

///|
fn c_mul(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  (a.0 * b.0 - a.1 * b.1, a.0 * b.1 + a.1 * b.0)
}

///|
fn c_div(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  let d = b.0 * b.0 + b.1 * b.1
  if d < 1.0e-30 {
    (0.0, 0.0)
  } else {
    ((a.0 * b.0 + a.1 * b.1) / d, (a.1 * b.0 - a.0 * b.1) / d)
  }
}

///|
fn c_sqrt(a : (Double, Double)) -> (Double, Double) {
  let r = @math.hypot(a.0, a.1)
  let re = ((r + a.0) * 0.5).max(0.0).sqrt()
  let im_mag = ((r - a.0) * 0.5).max(0.0).sqrt()
  let im = if a.1 < 0.0 { -im_mag } else { im_mag }
  (re, im)
}

///|
/// Complex Carlson symmetric elliptic integral `R_F(x, y, z)` via duplication theorem
/// (converges quadratically to machine precision in <= 12 iterations).
fn c_rf(
  x0 : (Double, Double),
  y0 : (Double, Double),
  z0 : (Double, Double),
) -> (Double, Double) {
  let mut x = x0
  let mut y = y0
  let mut z = z0
  for _i = 0; _i < 13; _i = _i + 1 {
    if (x.0 - y.0).abs() +
      (x.1 - y.1).abs() +
      (y.0 - z.0).abs() +
      (y.1 - z.1).abs() <
      1.0e-14 {
      break
    }
    let sx = c_sqrt(x)
    let sy = c_sqrt(y)
    let sz = c_sqrt(z)
    let lam = c_add(c_add(c_mul(sx, sy), c_mul(sy, sz)), c_mul(sz, sx))
    x = ((x.0 + lam.0) * 0.25, (x.1 + lam.1) * 0.25)
    y = ((y.0 + lam.0) * 0.25, (y.1 + lam.1) * 0.25)
    z = ((z.0 + lam.0) * 0.25, (z.1 + lam.1) * 0.25)
  }
  c_div((1.0, 0.0), c_sqrt(x))
}

///|
/// Conformal forward map of the unit disk `|z| <= 1` onto `[-K/2, K/2]^2`:
/// `w(z) = \int_0^z dt / sqrt(1 + t^4) = z * R_F(1 + i z^2, 1 - i z^2, 1)`.
fn adams_unit_disk_fwd(z : (Double, Double)) -> (Double, Double) {
  let z2 = c_mul(z, z)
  let a = (1.0 - z2.1, z2.0) // 1 + i * z^2
  let b = (1.0 + z2.1, -z2.0) // 1 - i * z^2
  c_mul(z, c_rf(a, b, (1.0, 0.0)))
}

///|
/// Exact complex Newton inverse of `adams_unit_disk_fwd` for `w` inside `[-K/2, K/2]^2`,
/// using the exact analytical derivative `dw/dz = 1 / sqrt(1 + z^4)`.
fn adams_unit_disk_inv(w : (Double, Double)) -> (Double, Double) {
  let half_k = 0.5 * ADAMS_K_HALF
  let mut z = (
    clamp(w.0 / half_k * 0.85, -0.98, 0.98),
    clamp(w.1 / half_k * 0.85, -0.98, 0.98),
  )
  for _i = 0; _i < 16; _i = _i + 1 {
    let fw = adams_unit_disk_fwd(z)
    let err = c_sub(fw, w)
    if err.0 * err.0 + err.1 * err.1 < 1.0e-26 {
      break
    }
    let z2 = c_mul(z, z)
    let z4 = c_mul(z2, z2)
    let inv_deriv = c_sqrt((1.0 + z4.0, z4.1)) // sqrt(1 + z^4) = 1 / (dw/dz)
    let dz = c_mul(err, inv_deriv)
    z = c_sub(z, dz)
    // Keep iterate within unit disk + small slack near corners
    let r = @math.hypot(z.0, z.1)
    if r > 1.0001 {
      z = (z.0 / r, z.1 / r)
    }
  }
  z
}

///|
/// Strictly conformal Spilhaus World Ocean Projection (`spilhaus`):
/// Connects the Pacific, Atlantic, Indian, Southern, and Arctic Oceans into one continuous
/// square frame by composing the Spilhaus (1942) oblique aspect with Adams World in a Square II.
#derive(Debug, Eq)
pub(all) struct SpilhausProj {
  a : Double
  rot : @rotation.Rotation3D
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn SpilhausProj::from_params(params : @types.ProjParams) -> SpilhausProj {
  let rot = @rotation.Rotation3D::from_center(
    SPILHAUS_POLE_LON_DEG + params.lon_0,
    center_lat=SPILHAUS_POLE_LAT_DEG + params.lat_0,
    roll_gamma=SPILHAUS_AZIMUTH_DEG + params.gamma,
  )
  {
    a: params.datum.ellipsoid.a,
    rot,
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
pub fn SpilhausProj::forward(
  self : SpilhausProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lon_deg = @types.rad_to_deg(lon_rad)
  let lat_deg = @types.rad_to_deg(
    clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI),
  )
  let v = self.rot.forward_vec3(@types.lonlat_to_vec3(lon_deg, lat_deg))
  let x_s = v.x
  let y_s = v.y
  let z_s = v.z
  let (u, vv) = if x_s >= 0.0 {
    let den = (1.0 + x_s).max(1.0e-12)
    adams_unit_disk_fwd((y_s / den, z_s / den))
  } else {
    let den = (1.0 - x_s).max(1.0e-12)
    let w = adams_unit_disk_fwd((y_s / den, z_s / den))
    if w.0.abs() >= w.1.abs() {
      let edge = if w.0 >= 0.0 { ADAMS_K_HALF } else { -ADAMS_K_HALF }
      (edge - w.0, w.1)
    } else {
      let edge = if w.1 >= 0.0 { ADAMS_K_HALF } else { -ADAMS_K_HALF }
      (w.0, edge - w.1)
    }
  }
  // Rotate +45° into axis-aligned square [-a*sqrt(2)*K, +a*sqrt(2)*K]^2
  let ux = 2.0 * (u - vv) * SQRT1_2
  let uy = 2.0 * (u + vv) * SQRT1_2
  @types.Coord2D::new(
    (self.a * ux + self.x_0) / self.to_meter,
    (self.a * uy + self.y_0) / self.to_meter,
  )
}

///|
pub fn SpilhausProj::inverse(
  self : SpilhausProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let ux = (x_in * self.to_meter - self.x_0) / self.a
  let uy = (y_in * self.to_meter - self.y_0) / self.a
  let half_side = ADAMS_K_HALF * 2.0.sqrt()
  if ux.abs() > half_side + 1.0e-4 || uy.abs() > half_side + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("Spilhaus coordinate outside square")
  }
  // Undo +45° rotation & 2x scale -> (u, v) in diamond |u| + |v| <= K
  let u = 0.5 * (ux + uy) * SQRT1_2
  let vv = 0.5 * (uy - ux) * SQRT1_2
  let half_k = 0.5 * ADAMS_K_HALF
  let (w, back_hemi) = if u.abs() <= half_k + 1.0e-9 &&
    vv.abs() <= half_k + 1.0e-9 {
    ((clamp(u, -half_k, half_k), clamp(vv, -half_k, half_k)), false)
  } else if u.abs() >= vv.abs() {
    let edge = if u >= 0.0 { ADAMS_K_HALF } else { -ADAMS_K_HALF }
    ((clamp(edge - u, -half_k, half_k), clamp(vv, -half_k, half_k)), true)
  } else {
    let edge = if vv >= 0.0 { ADAMS_K_HALF } else { -ADAMS_K_HALF }
    ((clamp(u, -half_k, half_k), clamp(edge - vv, -half_k, half_k)), true)
  }
  let z = adams_unit_disk_inv(w)
  let r2 = z.0 * z.0 + z.1 * z.1
  let denom = 1.0 + r2
  let x_front = (1.0 - r2) / denom
  let y_s = 2.0 * z.0 / denom
  let z_s = 2.0 * z.1 / denom
  let x_s = if back_hemi { -x_front } else { x_front }
  let rv = @types.Vec3::new(x_s, y_s, z_s).normalize()
  let geo = @types.vec3_to_lonlat(self.rot.inverse_vec3(rv))
  @types.Coord2D::new(@types.deg_to_rad(geo.x), @types.deg_to_rad(geo.y))
}
