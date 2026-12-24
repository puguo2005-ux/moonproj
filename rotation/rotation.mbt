///|
/// 3-axis spherical Euler rotation (`d3.geoRotation` semantics):
/// rotates geographic coordinates by yaw (`lambda_deg`), pitch (`phi_deg`), and roll (`gamma_deg`)
/// so ANY standard projection can be turned into an oblique, transverse, or tilted-pole aspect.
#derive(Debug, Eq)
pub(all) struct Rotation3D {
  lambda_deg : Double
  phi_deg : Double
  gamma_deg : Double
  dl : Double
  cos_phi : Double
  sin_phi : Double
  cos_gamma : Double
  sin_gamma : Double
  is_identity : Bool
}

///|
/// Construct a 3-axis spherical rotation that centers `(center_lon, center_lat)` at `(0, 0)`
/// and rolls the north axis counter-clockwise by `roll_gamma` degrees.
/// Equivalent to `d3.geoRotation([-center_lon, -center_lat, roll_gamma])`.
pub fn Rotation3D::from_center(
  center_lon : Double,
  center_lat~ : Double = 0.0,
  roll_gamma~ : Double = 0.0,
) -> Rotation3D {
  Rotation3D::new(-center_lon, -center_lat, roll_gamma)
}

///|
/// Construct a 3-axis spherical Euler rotation `[lambda_deg, phi_deg, gamma_deg]`:
/// 1. Shift longitude by `+lambda_deg`
/// 2. Pitch latitude by `+phi_deg` around the Y-axis
/// 3. Roll around the X-axis by `+gamma_deg`
pub fn Rotation3D::new(
  lambda_deg : Double,
  phi_deg : Double,
  gamma_deg : Double,
) -> Rotation3D {
  let dl = @types.deg_to_rad(@types.wrap_lon_deg(lambda_deg))
  let dp = @types.deg_to_rad(phi_deg)
  let dg = @types.deg_to_rad(gamma_deg)
  let is_identity = dl.abs() < 1.0e-12 &&
    dp.abs() < 1.0e-12 &&
    dg.abs() < 1.0e-12
  {
    lambda_deg,
    phi_deg,
    gamma_deg,
    dl,
    cos_phi: @math.cos(dp),
    sin_phi: @math.sin(dp),
    cos_gamma: @math.cos(dg),
    sin_gamma: @math.sin(dg),
    is_identity,
  }
}

///|
pub fn Rotation3D::identity() -> Rotation3D {
  Rotation3D::new(0.0, 0.0, 0.0)
}

///|
/// Forward rotate a geographic coordinate `(lon_deg, lat_deg)` into rotated spherical coordinates.
pub fn Rotation3D::forward(
  self : Rotation3D,
  lon_deg : Double,
  lat_deg : Double,
) -> @types.Coord2D {
  if self.is_identity {
    return @types.Coord2D::new(@types.wrap_lon_deg(lon_deg), lat_deg)
  }
  let lam = @types.wrap_lon_rad(@types.deg_to_rad(lon_deg) + self.dl)
  if self.sin_phi.abs() < 1.0e-14 && self.sin_gamma.abs() < 1.0e-14 {
    return @types.Coord2D::new(@types.rad_to_deg(lam), lat_deg)
  }
  let phi = @types.deg_to_rad(lat_deg)
  let cphi = @math.cos(phi)
  let x = @math.cos(lam) * cphi
  let y = @math.sin(lam) * cphi
  let z = @math.sin(phi)
  // Pitch around Y-axis by +phi, then roll around X-axis by +gamma
  let k = z * self.cos_phi + x * self.sin_phi
  let x1 = x * self.cos_phi - z * self.sin_phi
  let y1 = y * self.cos_gamma - k * self.sin_gamma
  let z1 = k * self.cos_gamma + y * self.sin_gamma
  let out_lon = @types.rad_to_deg(@math.atan2(y1, x1))
  let out_lat = @types.rad_to_deg(@math.asin(@types.clamp(z1, -1.0, 1.0)))
  @types.Coord2D::new(@types.wrap_lon_deg(out_lon), out_lat)
}

///|
/// Exact inverse 3-axis spherical rotation mapping rotated `(lon_deg, lat_deg)` back to true WGS84.
pub fn Rotation3D::inverse(
  self : Rotation3D,
  lon_deg : Double,
  lat_deg : Double,
) -> @types.Coord2D {
  if self.is_identity {
    return @types.Coord2D::new(@types.wrap_lon_deg(lon_deg), lat_deg)
  }
  if self.sin_phi.abs() < 1.0e-14 && self.sin_gamma.abs() < 1.0e-14 {
    return @types.Coord2D::new(
      @types.wrap_lon_deg(lon_deg - self.lambda_deg),
      lat_deg,
    )
  }
  let lam = @types.deg_to_rad(lon_deg)
  let phi = @types.deg_to_rad(lat_deg)
  let cphi = @math.cos(phi)
  let x1 = @math.cos(lam) * cphi
  let y1 = @math.sin(lam) * cphi
  let z1 = @math.sin(phi)
  // Undo roll (-gamma), then undo pitch (-phi)
  let k = z1 * self.cos_gamma - y1 * self.sin_gamma
  let y = y1 * self.cos_gamma + z1 * self.sin_gamma
  let x = x1 * self.cos_phi + k * self.sin_phi
  let z = k * self.cos_phi - x1 * self.sin_phi
  let out_lon = @types.rad_to_deg(
    @types.wrap_lon_rad(@math.atan2(y, x) - self.dl),
  )
  let out_lat = @types.rad_to_deg(@math.asin(@types.clamp(z, -1.0, 1.0)))
  @types.Coord2D::new(out_lon, out_lat)
}

///|
/// Forward rotate a unit-sphere 3D vector directly (avoids trig conversions during spherical clipping).
pub fn Rotation3D::forward_vec3(
  self : Rotation3D,
  v : @types.Vec3,
) -> @types.Vec3 {
  if self.is_identity {
    return v
  }
  let cl = @math.cos(self.dl)
  let sl = @math.sin(self.dl)
  let x = v.x * cl - v.y * sl
  let y = v.x * sl + v.y * cl
  let z = v.z
  let k = z * self.cos_phi + x * self.sin_phi
  let x1 = x * self.cos_phi - z * self.sin_phi
  let y1 = y * self.cos_gamma - k * self.sin_gamma
  let z1 = k * self.cos_gamma + y * self.sin_gamma
  @types.Vec3::new(x1, y1, z1)
}

///|
/// Inverse rotate a unit-sphere 3D vector back to original geographic orientation.
pub fn Rotation3D::inverse_vec3(
  self : Rotation3D,
  v : @types.Vec3,
) -> @types.Vec3 {
  if self.is_identity {
    return v
  }
  let k = v.z * self.cos_gamma - v.y * self.sin_gamma
  let y = v.y * self.cos_gamma + v.z * self.sin_gamma
  let x = v.x * self.cos_phi + k * self.sin_phi
  let z = k * self.cos_phi - v.x * self.sin_phi
  let cl = @math.cos(-self.dl)
  let sl = @math.sin(-self.dl)
  @types.Vec3::new(x * cl - y * sl, x * sl + y * cl, z)
}
