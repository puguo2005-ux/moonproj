///|
/// Six flagship global thematic, compromise, and interrupted cartographic projections
/// (100% absent from engineering CRS libraries like `mooncrs`):
///   1. Natural Earth (`natearth`) — Tom Patterson's polynomial compromise world projection
///   2. Winkel Tripel (`wintri`) — National Geographic Society official world projection
///   3. Kavrayskiy VII (`kav7`) — minimum-distortion pseudocylindrical compromise
///   4. Hammer (`hammer`) — equal-area modified azimuthal world projection
///   5. Aitoff (`aitoff`) — modified azimuthal compromise projection
///   6. Interrupted Goode Homolosine (`goode`) — 6-lobe interrupted equal-area projection

// ==================== 1. NATURAL EARTH (`natearth`) ====================

///|
fn clamp(v : Double, lo : Double, hi : Double) -> Double {
  @types.clamp(v, lo, hi)
}

///|
#derive(Debug, Eq)
pub(all) struct NaturalEarthProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn NaturalEarthProj::from_params(
  params : @types.ProjParams,
) -> NaturalEarthProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
fn ne_lx(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  0.870700 -
  0.131979 * p2 -
  0.013791 * p4 +
  p4 * p2 * (0.003971 * p4 - 0.001529 * p4 * p2)
}

///|
fn ne_dy(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  phi *
  (
    1.007226 +
    p2 * (0.015085 + p4 * (-0.044475 + 0.028874 * p2 - 0.005916 * p4))
  )
}

///|
fn ne_dy_deriv(phi : Double) -> Double {
  let p2 = phi * phi
  let p4 = p2 * p2
  1.007226 + p2 * (0.045255 + p4 * (-0.311325 + 0.259866 * p2 - 0.065076 * p4))
}

///|
pub fn NaturalEarthProj::forward(
  self : NaturalEarthProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let x = self.a * lam * ne_lx(phi)
  let y = self.a * ne_dy(phi)
  @types.Coord2D::new(
    (x + self.x_0) / self.to_meter,
    (y + self.y_0) / self.to_meter,
  )
}

///|
pub fn NaturalEarthProj::inverse(
  self : NaturalEarthProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  if y.abs() > 1.422392 + 1.0e-5 {
    raise @types.ProjError::OutOfDomain("NaturalEarth y outside domain")
  }
  let mut phi = clamp(y / 1.007226, -@types.HALF_PI, @types.HALF_PI)
  for _i = 0; _i < 15; _i = _i + 1 {
    let f = ne_dy(phi) - y
    let df = ne_dy_deriv(phi)
    if df.abs() < 1.0e-12 {
      break
    }
    let dphi = f / df
    phi = clamp(phi - dphi, -@types.HALF_PI, @types.HALF_PI)
    if dphi.abs() < 1.0e-12 {
      break
    }
  }
  let lx = ne_lx(phi)
  let lam = if lx.abs() > 1.0e-12 { x / lx } else { 0.0 }
  if lam.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("NaturalEarth x outside domain")
  }
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

// ==================== 2. AITOFF (`aitoff`) & WINKEL TRIPEL (`wintri`) ====================

///|
fn unnormalized_sinc(x : Double) -> Double {
  if x.abs() < 1.0e-8 {
    1.0 - x * x / 6.0
  } else {
    @math.sin(x) / x
  }
}

///|
fn aitoff_unit(lam : Double, phi : Double) -> (Double, Double) {
  let half_lam = 0.5 * lam
  let cphi = @math.cos(phi)
  let alpha = @math.acos(clamp(cphi * @math.cos(half_lam), -1.0, 1.0))
  let sc = unnormalized_sinc(alpha)
  if sc.abs() < 1.0e-15 {
    (0.0, 0.0)
  } else {
    (2.0 * cphi * @math.sin(half_lam) / sc, @math.sin(phi) / sc)
  }
}

///|
#derive(Debug, Eq)
pub(all) struct AitoffProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn AitoffProj::from_params(params : @types.ProjParams) -> AitoffProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
pub fn AitoffProj::forward(
  self : AitoffProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let (ux, uy) = aitoff_unit(lam, phi)
  @types.Coord2D::new(
    (self.a * ux + self.x_0) / self.to_meter,
    (self.a * uy + self.y_0) / self.to_meter,
  )
}

///|
fn newton_2d_invert(
  target_x : Double,
  target_y : Double,
  fwd : (Double, Double) -> (Double, Double),
  init_lam : Double,
  init_phi : Double,
) -> (Double, Double) raise @types.ProjError {
  let mut lam = clamp(init_lam, -@types.PI, @types.PI)
  let mut phi = clamp(
    init_phi,
    -@types.HALF_PI + 1.0e-7,
    @types.HALF_PI - 1.0e-7,
  )
  let eps = 1.0e-6
  for _i = 0; _i < 24; _i = _i + 1 {
    let (fx, fy) = fwd(lam, phi)
    let rx = fx - target_x
    let ry = fy - target_y
    if rx * rx + ry * ry < 1.0e-22 {
      return (lam, phi)
    }
    let (fx_l, fy_l) = fwd(lam + eps, phi)
    let (fx_p, fy_p) = fwd(lam, phi + eps)
    let j00 = (fx_l - fx) / eps
    let j10 = (fy_l - fy) / eps
    let j01 = (fx_p - fx) / eps
    let j11 = (fy_p - fy) / eps
    let det = j00 * j11 - j01 * j10
    if det.abs() < 1.0e-14 {
      break
    }
    let dlam = (j11 * rx - j01 * ry) / det
    let dphi = (-j10 * rx + j00 * ry) / det
    lam = clamp(lam - dlam, -@types.PI - 0.05, @types.PI + 0.05)
    phi = clamp(phi - dphi, -@types.HALF_PI, @types.HALF_PI)
    if dlam.abs() < 1.0e-11 && dphi.abs() < 1.0e-11 {
      break
    }
  }
  let (fx, fy) = fwd(lam, phi)
  if (fx - target_x).abs() > 1.0e-3 ||
    (fy - target_y).abs() > 1.0e-3 ||
    lam.abs() > @types.PI + 1.0e-3 {
    raise @types.ProjError::OutOfDomain("point outside projection domain")
  }
  (
    clamp(lam, -@types.PI, @types.PI),
    clamp(phi, -@types.HALF_PI, @types.HALF_PI),
  )
}

///|
pub fn AitoffProj::inverse(
  self : AitoffProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  if x * x / (@types.PI * @types.PI) + y * y / (@types.HALF_PI * @types.HALF_PI) >
    1.02 {
    raise @types.ProjError::OutOfDomain("Aitoff point outside ellipse")
  }
  let (lam, phi) = newton_2d_invert(x, y, aitoff_unit, x, y)
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

///|
#derive(Debug, Eq)
pub(all) struct WinkelTripelProj {
  a : Double
  lon_0 : Double
  cos_phi1 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn WinkelTripelProj::from_params(
  params : @types.ProjParams,
) -> WinkelTripelProj {
  // Standard Winkel Tripel uses phi_1 = acos(2 / PI) ≈ 50.467°
  let cos_phi1 = match params.lat_1 {
    Some(l1) => @math.cos(@types.deg_to_rad(l1))
    None => 2.0 / @types.PI
  }
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    cos_phi1,
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
fn wintri_unit(
  lam : Double,
  phi : Double,
  cos_phi1 : Double,
) -> (Double, Double) {
  let (ax, ay) = aitoff_unit(lam, phi)
  (0.5 * (lam * cos_phi1 + ax), 0.5 * (phi + ay))
}

///|
pub fn WinkelTripelProj::forward(
  self : WinkelTripelProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let (ux, uy) = wintri_unit(lam, phi, self.cos_phi1)
  @types.Coord2D::new(
    (self.a * ux + self.x_0) / self.to_meter,
    (self.a * uy + self.y_0) / self.to_meter,
  )
}

///|
pub fn WinkelTripelProj::inverse(
  self : WinkelTripelProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  if y.abs() > @types.HALF_PI + 0.01 || x.abs() > @types.PI + 0.05 {
    raise @types.ProjError::OutOfDomain("Winkel Tripel point outside domain")
  }
  let cp1 = self.cos_phi1
  let (lam, phi) = newton_2d_invert(
    x,
    y,
    (l, p) => wintri_unit(l, p, cp1),
    x / cp1.max(0.2),
    y,
  )
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

// ==================== 3. KAVRAYSKIY VII (`kav7`) ====================

///|
#derive(Debug, Eq)
pub(all) struct Kavrayskiy7Proj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn Kavrayskiy7Proj::from_params(
  params : @types.ProjParams,
) -> Kavrayskiy7Proj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
pub fn Kavrayskiy7Proj::forward(
  self : Kavrayskiy7Proj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let s = (1.0 / 3.0 - phi / @types.PI * (phi / @types.PI)).max(0.0).sqrt()
  let x = self.a * 1.5 * lam * s
  let y = self.a * phi
  @types.Coord2D::new(
    (x + self.x_0) / self.to_meter,
    (y + self.y_0) / self.to_meter,
  )
}

///|
pub fn Kavrayskiy7Proj::inverse(
  self : Kavrayskiy7Proj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  if y.abs() > @types.HALF_PI + 1.0e-5 {
    raise @types.ProjError::OutOfDomain("Kavrayskiy VII y outside domain")
  }
  let phi = clamp(y, -@types.HALF_PI, @types.HALF_PI)
  let s = (1.0 / 3.0 - phi / @types.PI * (phi / @types.PI)).max(1.0e-12).sqrt()
  let lam = x / (1.5 * s)
  if lam.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("Kavrayskiy VII x outside domain")
  }
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

// ==================== 4. HAMMER EQUAL-AREA (`hammer`) ====================

///|
#derive(Debug, Eq)
pub(all) struct HammerProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn HammerProj::from_params(params : @types.ProjParams) -> HammerProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
pub fn HammerProj::forward(
  self : HammerProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let cphi = @math.cos(phi)
  let half_lam = 0.5 * lam
  let denom = (1.0 + cphi * @math.cos(half_lam)).max(1.0e-12).sqrt()
  let sqrt2 = 2.0.sqrt()
  let x = self.a * 2.0 * sqrt2 * cphi * @math.sin(half_lam) / denom
  let y = self.a * sqrt2 * @math.sin(phi) / denom
  @types.Coord2D::new(
    (x + self.x_0) / self.to_meter,
    (y + self.y_0) / self.to_meter,
  )
}

///|
pub fn HammerProj::inverse(
  self : HammerProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  let z2 = 1.0 - x / 4.0 * (x / 4.0) - y / 2.0 * (y / 2.0)
  if z2 < 0.0 {
    raise @types.ProjError::OutOfDomain("Hammer point outside ellipse")
  }
  let z = z2.sqrt()
  let lam = 2.0 * @math.atan2(z * x, 2.0 * (2.0 * z * z - 1.0))
  let phi = @math.asin(clamp(z * y, -1.0, 1.0))
  if lam.abs() > @types.PI + 1.0e-4 {
    raise @types.ProjError::OutOfDomain("Hammer longitude outside domain")
  }
  @types.Coord2D::new(wrap_lon(lam + self.lon_0), phi)
}

// ==================== 5. INTERRUPTED GOODE HOMOLOSINE (`goode`) ====================

///|
/// Classic 6-lobe Interrupted Goode Homolosine equal-area world projection:
/// - Joins Sinusoidal (`|lat| <= 40°44'11.8"`) with Mollweide (`|lat| > 40°44'11.8"`)
/// - 2 Northern Lobes: `[-180, -40]` (CM `-100°`), `[-40, 180]` (CM `+30°`)
/// - 4 Southern Lobes: `[-180, -100]` (CM `-160°`), `[-100, -20]` (CM `-60°`), `[-20, 80]` (CM `+20°`), `[80, 180]` (CM `+140°`)
const GOODE_JOIN_LAT : Double = 0.710987989993 // 40°44'11.8" in radians

///|
const GOODE_Y_SHIFT : Double = 0.0528035274542

///|
#derive(Debug, Eq)
pub(all) struct GoodeHomolosineProj {
  a : Double
  lon_0 : Double
  x_0 : Double
  y_0 : Double
  to_meter : Double
}

///|
pub fn GoodeHomolosineProj::from_params(
  params : @types.ProjParams,
) -> GoodeHomolosineProj {
  {
    a: params.datum.ellipsoid.a,
    lon_0: @types.deg_to_rad(params.lon_0),
    x_0: params.x_0,
    y_0: params.y_0,
    to_meter: params.to_meter,
  }
}

///|
fn goode_lobe_cm_deg(lon_deg : Double, lat_rad : Double) -> Double {
  if lat_rad >= 0.0 {
    if lon_deg < -40.0 {
      -100.0
    } else {
      30.0
    }
  } else if lon_deg < -100.0 {
    -160.0
  } else if lon_deg < -20.0 {
    -60.0
  } else if lon_deg < 80.0 {
    20.0
  } else {
    140.0
  }
}

///|
fn goode_moll_theta(phi : Double) -> Double {
  let target = @types.PI * @math.sin(phi)
  let mut th = phi
  for _i = 0; _i < 16; _i = _i + 1 {
    let f = 2.0 * th + @math.sin(2.0 * th) - target
    let df = 2.0 + 2.0 * @math.cos(2.0 * th)
    if df.abs() < 1.0e-12 {
      break
    }
    let dth = f / df
    th = clamp(th - dth, -@types.HALF_PI, @types.HALF_PI)
    if dth.abs() < 1.0e-12 {
      break
    }
  }
  th
}

///|
pub fn GoodeHomolosineProj::forward(
  self : GoodeHomolosineProj,
  lon_rad : Double,
  lat_rad : Double,
) -> @types.Coord2D {
  let lam = wrap_lon(lon_rad - self.lon_0)
  let phi = clamp(lat_rad, -@types.HALF_PI, @types.HALF_PI)
  let lon_deg = @types.rad_to_deg(lam)
  let cm_rad = @types.deg_to_rad(goode_lobe_cm_deg(lon_deg, phi))
  let dlam = lam - cm_rad
  let (ux, uy) = if phi.abs() <= GOODE_JOIN_LAT {
    // Sinusoidal zone
    (cm_rad + dlam * @math.cos(phi), phi)
  } else {
    // Mollweide zone (shifted to join smoothly at GOODE_JOIN_LAT)
    let th = goode_moll_theta(phi)
    let sqrt2 = 2.0.sqrt()
    let x = cm_rad + 2.0 * sqrt2 / @types.PI * dlam * @math.cos(th)
    let sign = if phi >= 0.0 { 1.0 } else { -1.0 }
    let y = sqrt2 * @math.sin(th) - sign * GOODE_Y_SHIFT
    (x, y)
  }
  @types.Coord2D::new(
    (self.a * ux + self.x_0) / self.to_meter,
    (self.a * uy + self.y_0) / self.to_meter,
  )
}

///|
pub fn GoodeHomolosineProj::inverse(
  self : GoodeHomolosineProj,
  x_in : Double,
  y_in : Double,
) -> @types.Coord2D raise @types.ProjError {
  if x_in.is_nan() || y_in.is_nan() || x_in.is_inf() || y_in.is_inf() {
    raise @types.ProjError::InvalidParameter("GoodeHomolosine non-finite input")
  }
  let x = (x_in * self.to_meter - self.x_0) / self.a
  let y = (y_in * self.to_meter - self.y_0) / self.a
  if x.abs() > @types.PI + 0.05 {
    raise @types.ProjError::OutOfDomain("GoodeHomolosine x outside domain")
  }
  let x_deg = @types.rad_to_deg(x)
  let cm_deg = goode_lobe_cm_deg(x_deg, y)
  let cm_rad = @types.deg_to_rad(cm_deg)
  let (dlam, phi) = if y.abs() <= GOODE_JOIN_LAT {
    let c = @math.cos(y)
    if c.abs() < 1.0e-12 {
      (0.0, y)
    } else {
      ((x - cm_rad) / c, y)
    }
  } else {
    let sign = if y >= 0.0 { 1.0 } else { -1.0 }
    let sqrt2 = 2.0.sqrt()
    let s = (y + sign * GOODE_Y_SHIFT) / sqrt2
    if s.abs() > 1.0 + 1.0e-7 {
      raise @types.ProjError::OutOfDomain("Goode Homolosine y outside domain")
    }
    let th = @math.asin(clamp(s, -1.0, 1.0))
    let cth = @math.cos(th)
    let dl = if cth.abs() < 1.0e-12 {
      0.0
    } else {
      @types.PI * (x - cm_rad) / (2.0 * sqrt2 * cth)
    }
    let p_sin = (2.0 * th + @math.sin(2.0 * th)) / @types.PI
    if p_sin.abs() > 1.0 + 1.0e-7 {
      raise @types.ProjError::OutOfDomain("Goode Homolosine phi outside domain")
    }
    (dl, @math.asin(clamp(p_sin, -1.0, 1.0)))
  }
  let lam_deg = cm_deg + @types.rad_to_deg(dlam)
  // Verify point lies inside its assigned lobe bounds (reject ocean cuts!)
  let (lo_min, lo_max) = if phi >= 0.0 {
    if cm_deg < 0.0 {
      (-180.0, -40.0)
    } else {
      (-40.0, 180.0)
    }
  } else if cm_deg < -100.0 {
    (-180.0, -100.0)
  } else if cm_deg < 0.0 {
    (-100.0, -20.0)
  } else if cm_deg < 80.0 {
    (-20.0, 80.0)
  } else {
    (80.0, 180.0)
  }
  if lam_deg < lo_min - 0.05 || lam_deg > lo_max + 0.05 {
    raise @types.ProjError::OutOfDomain(
      "point falls inside Goode ocean interruption cut",
    )
  }
  @types.Coord2D::new(wrap_lon(@types.deg_to_rad(lam_deg) + self.lon_0), phi)
}

// ==================== 6. UNIFIED 3-AXIS ROTATED CARTOGRAPHIC PROJECTION ====================

///|
/// High-level cartographic projection combining any of the 27 projections with
/// 3-axis spherical Euler rotation (`Rotation3D`), supporting oblique/transverse aspects!
#derive(Debug, Eq)
pub(all) struct CartoProjection {
  id : String
  proj : Projection
  rotation : @rotation.Rotation3D
  is_azimuthal : Bool
  is_interrupted : Bool
}

///|
pub fn CartoProjection::from_params(
  params : @types.ProjParams,
) -> CartoProjection raise @types.ProjError {
  // When gamma != 0 OR (non-azimuthal && lat_0 != 0), use true 3-axis spherical rotation
  // and run the underlying projection centered at (0, 0)!
  let is_az = match params.proj {
    "ortho" | "laea" | "stere" | "aeqd" | "gnom" => true
    _ => false
  }
  let is_conic = match params.proj {
    "aea" | "lcc" | "eqdc" | "poly" => true
    _ => false
  }
  let is_self_rot = params.proj == "spilhaus"
  let use_3axis = !is_self_rot &&
    (
      params.gamma.abs() > 1.0e-9 ||
      (!is_az && !is_conic && params.lat_0.abs() > 1.0e-9)
    )
  let (eff_params, rot) = if use_3axis {
    let r = @rotation.Rotation3D::from_center(
      params.lon_0,
      center_lat=if is_conic { 0.0 } else { params.lat_0 },
      roll_gamma=params.gamma,
    )
    (
      @types.ProjParams::new(
        params.proj,
        lon_0=0.0,
        lat_0=if is_conic { params.lat_0 } else { 0.0 },
        gamma=0.0,
        lat_1?=params.lat_1,
        lat_2?=params.lat_2,
        lat_ts?=params.lat_ts,
        k_0=params.k_0,
        x_0=params.x_0,
        y_0=params.y_0,
        to_meter=params.to_meter,
        over=params.over,
        datum=params.datum,
      ),
      r,
    )
  } else {
    (params, @rotation.Rotation3D::identity())
  }
  let p = Projection::from_params(eff_params)
  {
    id: params.proj,
    proj: p,
    rotation: rot,
    is_azimuthal: is_az,
    is_interrupted: params.proj == "goode",
  }
}

///|
/// Project geographic `(lon_deg, lat_deg)` through optional 3-axis spherical rotation into `(x, y)`.
pub fn CartoProjection::forward_deg(
  self : CartoProjection,
  lon_deg : Double,
  lat_deg : Double,
) -> @types.Coord2D raise @types.ProjError {
  if lon_deg.is_nan() ||
    lat_deg.is_nan() ||
    lon_deg.is_inf() ||
    lat_deg.is_inf() {
    raise @types.ProjError::InvalidParameter("non-finite geographic coordinate")
  }
  let pt = if self.rotation.is_identity {
    @types.Coord2D::new(lon_deg, lat_deg)
  } else {
    self.rotation.forward(lon_deg, lat_deg)
  }
  self.proj.forward(@types.deg_to_rad(pt.x), @types.deg_to_rad(pt.y))
}

///|
/// Invert projected `(x, y)` back into true geographic `(lon_deg, lat_deg)`.
pub fn CartoProjection::inverse_deg(
  self : CartoProjection,
  x : Double,
  y : Double,
) -> @types.Coord2D raise @types.ProjError {
  if x.is_nan() || y.is_nan() || x.is_inf() || y.is_inf() {
    raise @types.ProjError::InvalidParameter("non-finite projected coordinate")
  }
  let rad = self.proj.inverse(x, y)
  let deg = @types.Coord2D::new(
    @types.rad_to_deg(rad.x),
    @types.rad_to_deg(rad.y),
  )
  if self.rotation.is_identity {
    deg
  } else {
    self.rotation.inverse(deg.x, deg.y)
  }
}
