///|
/// Local East-North-Up (ENU) topocentric coordinates in meters.
#derive(Debug, Eq)
pub(all) struct Enu {
  east : Double
  north : Double
  up : Double
}

///|
/// Local North-East-Down (NED) aerospace/robotics coordinates in meters.
#derive(Debug, Eq)
pub(all) struct Ned {
  north : Double
  east : Double
  down : Double
}

///|
/// Local Azimuth-Elevation-Range (AER) spherical radar/satellite tracking coordinates.
/// - `azimuth_deg`: clockwise from true North in `[0, 360)`
/// - `elevation_deg`: angle above local horizon in `[-90, 90]`
/// - `range_m`: 3D slant range in meters
#derive(Debug, Eq)
pub(all) struct Aer {
  azimuth_deg : Double
  elevation_deg : Double
  range_m : Double
}

///|
/// Topocentric reference observer with precomputed ECEF origin and tangent-plane basis.
#derive(Debug, Eq)
pub struct Observer {
  lon_deg : Double
  lat_deg : Double
  h_m : Double
  ellipsoid : @types.Ellipsoid
  ecef : @types.Coord3D
  sin_lon : Double
  cos_lon : Double
  sin_lat : Double
  cos_lat : Double
}

///|
/// Create a topocentric `Observer` at `(lon_deg, lat_deg, h_m)` on `ellipsoid`.
pub fn Observer::new(
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
  ellipsoid : @types.Ellipsoid,
) -> Observer {
  let lon = @types.deg_to_rad(lon_deg)
  let lat = @types.deg_to_rad(lat_deg)
  let ecef = @datum.geodetic_to_ecef(lon, lat, h_m, ellipsoid)
  {
    lon_deg,
    lat_deg,
    h_m,
    ellipsoid,
    ecef,
    sin_lon: @math.sin(lon),
    cos_lon: @math.cos(lon),
    sin_lat: @math.sin(lat),
    cos_lat: @math.cos(lat),
  }
}

///|
/// Create a WGS84 topocentric `Observer`.
pub fn Observer::wgs84(
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
) -> Observer {
  Observer::new(lon_deg, lat_deg, h_m, @types.Ellipsoid::wgs84())
}

///|
/// Convert geocentric ECEF coordinates (meters) to local ENU relative to `self`.
pub fn Observer::ecef_to_enu(self : Observer, target : @types.Coord3D) -> Enu {
  let dx = target.x - self.ecef.x
  let dy = target.y - self.ecef.y
  let dz = target.z - self.ecef.z
  let east = -self.sin_lon * dx + self.cos_lon * dy
  let north = -self.sin_lat * self.cos_lon * dx -
    self.sin_lat * self.sin_lon * dy +
    self.cos_lat * dz
  let up = self.cos_lat * self.cos_lon * dx +
    self.cos_lat * self.sin_lon * dy +
    self.sin_lat * dz
  { east, north, up, }
}

///|
/// Convert local ENU coordinates (meters) back to geocentric ECEF (meters).
pub fn Observer::enu_to_ecef(self : Observer, enu : Enu) -> @types.Coord3D {
  let dx = -self.sin_lon * enu.east -
    self.sin_lat * self.cos_lon * enu.north +
    self.cos_lat * self.cos_lon * enu.up
  let dy = self.cos_lon * enu.east -
    self.sin_lat * self.sin_lon * enu.north +
    self.cos_lat * self.sin_lon * enu.up
  let dz = self.cos_lat * enu.north + self.sin_lat * enu.up
  @types.Coord3D::new(self.ecef.x + dx, self.ecef.y + dy, self.ecef.z + dz)
}

///|
/// Convert target geodetic `(lon_deg, lat_deg, h_m)` to local ENU.
pub fn Observer::geodetic_to_enu(
  self : Observer,
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
) -> Enu {
  let target_ecef = @datum.geodetic_to_ecef_deg(
    lon_deg,
    lat_deg,
    h_m,
    self.ellipsoid,
  )
  self.ecef_to_enu(target_ecef)
}

///|
/// Convert local ENU back to geodetic `(lon_deg, lat_deg, h_m)`.
pub fn Observer::enu_to_geodetic(self : Observer, enu : Enu) -> @types.Coord3D {
  let target_ecef = self.enu_to_ecef(enu)
  @datum.ecef_to_geodetic_deg(target_ecef, self.ellipsoid)
}

///|
pub fn enu_to_ned(enu : Enu) -> Ned {
  { north: enu.north, east: enu.east, down: -enu.up, }
}

///|
pub fn ned_to_enu(ned : Ned) -> Enu {
  { east: ned.east, north: ned.north, up: -ned.down, }
}

///|
pub fn Observer::geodetic_to_ned(
  self : Observer,
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
) -> Ned {
  enu_to_ned(self.geodetic_to_enu(lon_deg, lat_deg, h_m))
}

///|
pub fn Observer::ned_to_geodetic(self : Observer, ned : Ned) -> @types.Coord3D {
  self.enu_to_geodetic(ned_to_enu(ned))
}

///|
/// Convert local ENU to Azimuth-Elevation-Range (AER).
pub fn enu_to_aer(enu : Enu) -> Aer {
  let horiz = @math.hypot(enu.east, enu.north)
  let range_m = @math.hypot(horiz, enu.up)
  let elev = @types.rad_to_deg(@math.atan2(enu.up, horiz))
  let raw_azi = @types.rad_to_deg(@math.atan2(enu.east, enu.north))
  let mut azi = raw_azi - 360.0 * (raw_azi / 360.0).floor()
  if azi >= 360.0 || azi < 0.0 {
    azi = 0.0
  }
  { azimuth_deg: azi, elevation_deg: elev, range_m, }
}

///|
/// Convert Azimuth-Elevation-Range (AER) to local ENU.
pub fn aer_to_enu(aer : Aer) -> Enu {
  let az = @types.deg_to_rad(aer.azimuth_deg)
  let el = @types.deg_to_rad(aer.elevation_deg)
  let horiz = aer.range_m * @math.cos(el)
  {
    east: horiz * @math.sin(az),
    north: horiz * @math.cos(az),
    up: aer.range_m * @math.sin(el),
  }
}

///|
pub fn Observer::geodetic_to_aer(
  self : Observer,
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
) -> Aer {
  enu_to_aer(self.geodetic_to_enu(lon_deg, lat_deg, h_m))
}

///|
pub fn Observer::aer_to_geodetic(self : Observer, aer : Aer) -> @types.Coord3D {
  self.enu_to_geodetic(aer_to_enu(aer))
}

///|
/// Check whether a target `(lon_deg, lat_deg, h_m)` lies above the observer's local tangent horizon.
pub fn Observer::is_above_horizon(
  self : Observer,
  lon_deg : Double,
  lat_deg : Double,
  h_m : Double,
) -> Bool {
  self.geodetic_to_enu(lon_deg, lat_deg, h_m).up > 0.0
}
