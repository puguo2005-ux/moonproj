///|
/// Result of an ellipsoidal geodesic or rhumb inverse calculation.
#derive(Debug, Eq)
pub(all) struct GeodesicInverse {
  distance_m : Double
  azi1_deg : Double // forward azimuth at point 1 in [0, 360)
  azi2_deg : Double // forward azimuth at point 2 in [0, 360)
}

///|
/// Result of an ellipsoidal geodesic or rhumb direct calculation.
#derive(Debug, Eq)
pub(all) struct GeodesicDirect {
  lon2_deg : Double
  lat2_deg : Double
  azi2_deg : Double // forward azimuth at destination in [0, 360)
}

///|
fn norm_azimuth_deg(rad : Double) -> Double {
  let deg = @types.rad_to_deg(rad)
  if deg.is_nan() || deg.is_inf() {
    return deg
  }
  let mut x = deg - 360.0 * (deg / 360.0).floor()
  if x >= 360.0 || x < 0.0 {
    x = 0.0
  }
  x
}

///|
fn wrap_lon_deg(deg : Double) -> Double {
  if deg.is_nan() || deg.is_inf() {
    return deg
  }
  if deg >= -180.0 && deg <= 180.0 {
    return deg
  }
  let mut d = deg - 360.0 * ((deg + 180.0) / 360.0).floor()
  if d > 180.0 {
    d = d - 360.0
  } else if d < -180.0 {
    d = d + 360.0
  }
  d
}

///|
fn spherical_inverse_fallback(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
  ellps : @types.Ellipsoid,
) -> GeodesicInverse {
  let r_mean = (2.0 * ellps.a + ellps.b) / 3.0
  let dlon = @projections.wrap_lon(lon2 - lon1)
  let s1 = @math.sin(lat1)
  let c1 = @math.cos(lat1)
  let s2 = @math.sin(lat2)
  let c2 = @math.cos(lat2)
  let cos_sig = @projections.clamp_unit(s1 * s2 + c1 * c2 * @math.cos(dlon))
  let sig = @math.acos(cos_sig)
  let azi1 = @math.atan2(
    @math.sin(dlon) * c2,
    c1 * s2 - s1 * c2 * @math.cos(dlon),
  )
  let azi2 = @math.atan2(
    @math.sin(dlon) * c1,
    -c2 * s1 + s2 * c1 * @math.cos(dlon),
  )
  {
    distance_m: r_mean * sig,
    azi1_deg: norm_azimuth_deg(azi1),
    azi2_deg: norm_azimuth_deg(azi2),
  }
}

///|
/// Ellipsoidal geodesic inverse problem (Vincenty's exact formula with antipodal fallback).
/// Computes shortest surface distance (meters) and forward azimuths (degrees clockwise from North).
pub fn inverse(
  lon1_deg : Double,
  lat1_deg : Double,
  lon2_deg : Double,
  lat2_deg : Double,
  ellps : @types.Ellipsoid,
) -> GeodesicInverse {
  let lon1 = @types.deg_to_rad(lon1_deg)
  let lat1 = @types.deg_to_rad(lat1_deg)
  let lon2 = @types.deg_to_rad(lon2_deg)
  let lat2 = @types.deg_to_rad(lat2_deg)
  let l_diff = @projections.wrap_lon(lon2 - lon1)

  if (lat1 - lat2).abs() < 1.0e-13 && l_diff.abs() < 1.0e-13 {
    return { distance_m: 0.0, azi1_deg: 0.0, azi2_deg: 0.0, }
  }
  if ellps.f < 1.0e-12 {
    return spherical_inverse_fallback(lon1, lat1, lon2, lat2, ellps)
  }

  let a = ellps.a
  let b = ellps.b
  let f = ellps.f
  let u1 = @math.atan((1.0 - f) * @math.tan(lat1))
  let u2 = @math.atan((1.0 - f) * @math.tan(lat2))
  let sin_u1 = @math.sin(u1)
  let cos_u1 = @math.cos(u1)
  let sin_u2 = @math.sin(u2)
  let cos_u2 = @math.cos(u2)

  let mut lam = l_diff
  let mut sin_sig = 0.0
  let mut cos_sig = 0.0
  let mut sig = 0.0
  let mut cos_sq_alpha = 0.0
  let mut cos_2sig_m = 0.0
  let mut converged = false

  for _i = 0; _i < 200; _i = _i + 1 {
    let sin_lam = @math.sin(lam)
    let cos_lam = @math.cos(lam)
    let t1 = cos_u2 * sin_lam
    let t2 = cos_u1 * sin_u2 - sin_u1 * cos_u2 * cos_lam
    sin_sig = @math.hypot(t1, t2)
    cos_sig = sin_u1 * sin_u2 + cos_u1 * cos_u2 * cos_lam
    if sin_sig < 1.0e-15 {
      if cos_sig >= 0.0 {
        return { distance_m: 0.0, azi1_deg: 0.0, azi2_deg: 0.0, }
      } else {
        return spherical_inverse_fallback(lon1, lat1, lon2, lat2, ellps)
      }
    }
    sig = @math.atan2(sin_sig, cos_sig)
    let sin_alpha = cos_u1 * cos_u2 * sin_lam / sin_sig
    cos_sq_alpha = 1.0 - sin_alpha * sin_alpha
    cos_2sig_m = if cos_sq_alpha.abs() < 1.0e-15 {
      0.0
    } else {
      cos_sig - 2.0 * sin_u1 * sin_u2 / cos_sq_alpha
    }
    let c = f / 16.0 * cos_sq_alpha * (4.0 + f * (4.0 - 3.0 * cos_sq_alpha))
    let next_lam = l_diff +
      (1.0 - c) *
      f *
      sin_alpha *
      (
        sig +
        c *
        sin_sig *
        (cos_2sig_m + c * cos_sig * (-1.0 + 2.0 * cos_2sig_m * cos_2sig_m))
      )
    if (next_lam - lam).abs() < 1.0e-12 {
      lam = next_lam
      converged = true
      break
    }
    lam = next_lam
    if lam.abs() > @types.PI {
      break
    }
  }

  if !converged {
    return spherical_inverse_fallback(lon1, lat1, lon2, lat2, ellps)
  }

  let u_sq = cos_sq_alpha * (a * a - b * b) / (b * b)
  let big_a = 1.0 +
    u_sq / 16384.0 * (4096.0 + u_sq * (-768.0 + u_sq * (320.0 - 175.0 * u_sq)))
  let big_b = u_sq /
    1024.0 *
    (256.0 + u_sq * (-128.0 + u_sq * (74.0 - 47.0 * u_sq)))
  let delta_sig = big_b *
    sin_sig *
    (
      cos_2sig_m +
      big_b /
      4.0 *
      (
        cos_sig * (-1.0 + 2.0 * cos_2sig_m * cos_2sig_m) -
        big_b /
        6.0 *
        cos_2sig_m *
        (-3.0 + 4.0 * sin_sig * sin_sig) *
        (-3.0 + 4.0 * cos_2sig_m * cos_2sig_m)
      )
    )
  let distance_m = b * big_a * (sig - delta_sig)

  let azi1 = @math.atan2(
    cos_u2 * @math.sin(lam),
    cos_u1 * sin_u2 - sin_u1 * cos_u2 * @math.cos(lam),
  )
  let azi2 = @math.atan2(
    cos_u1 * @math.sin(lam),
    -sin_u1 * cos_u2 + cos_u1 * sin_u2 * @math.cos(lam),
  )
  {
    distance_m,
    azi1_deg: norm_azimuth_deg(azi1),
    azi2_deg: norm_azimuth_deg(azi2),
  }
}

///|
/// Ellipsoidal geodesic direct problem (Vincenty's exact formula).
/// Given starting `(lon1_deg, lat1_deg)`, forward azimuth `azi1_deg`, and distance `distance_m`,
/// returns destination `(lon2_deg, lat2_deg)` and final azimuth `azi2_deg`.
pub fn direct(
  lon1_deg : Double,
  lat1_deg : Double,
  azi1_deg : Double,
  distance_m : Double,
  ellps : @types.Ellipsoid,
) -> GeodesicDirect {
  let lon1 = @types.deg_to_rad(lon1_deg)
  let lat1 = @types.deg_to_rad(lat1_deg)
  let alpha1 = @types.deg_to_rad(azi1_deg)
  if distance_m.abs() < 1.0e-12 {
    return {
      lon2_deg: wrap_lon_deg(lon1_deg),
      lat2_deg: lat1_deg,
      azi2_deg: norm_azimuth_deg(alpha1),
    }
  }
  let a = ellps.a
  let b = ellps.b
  let f = ellps.f
  let sin_a1 = @math.sin(alpha1)
  let cos_a1 = @math.cos(alpha1)
  let tan_u1 = (1.0 - f) * @math.tan(lat1)
  let cos_u1 = 1.0 / (1.0 + tan_u1 * tan_u1).sqrt()
  let sin_u1 = tan_u1 * cos_u1
  let sig1 = @math.atan2(tan_u1, cos_a1)
  let sin_alpha = cos_u1 * sin_a1
  let cos_sq_alpha = 1.0 - sin_alpha * sin_alpha
  let u_sq = cos_sq_alpha * (a * a - b * b) / (b * b)
  let big_a = 1.0 +
    u_sq / 16384.0 * (4096.0 + u_sq * (-768.0 + u_sq * (320.0 - 175.0 * u_sq)))
  let big_b = u_sq /
    1024.0 *
    (256.0 + u_sq * (-128.0 + u_sq * (74.0 - 47.0 * u_sq)))

  let mut sig = distance_m / (b * big_a)
  let mut cos_2sig_m = 0.0
  let mut sin_sig = 0.0
  let mut cos_sig = 0.0
  for _i = 0; _i < 200; _i = _i + 1 {
    cos_2sig_m = @math.cos(2.0 * sig1 + sig)
    sin_sig = @math.sin(sig)
    cos_sig = @math.cos(sig)
    let delta_sig = big_b *
      sin_sig *
      (
        cos_2sig_m +
        big_b /
        4.0 *
        (
          cos_sig * (-1.0 + 2.0 * cos_2sig_m * cos_2sig_m) -
          big_b /
          6.0 *
          cos_2sig_m *
          (-3.0 + 4.0 * sin_sig * sin_sig) *
          (-3.0 + 4.0 * cos_2sig_m * cos_2sig_m)
        )
      )
    let next_sig = distance_m / (b * big_a) + delta_sig
    if (next_sig - sig).abs() < 1.0e-12 {
      sig = next_sig
      break
    }
    sig = next_sig
  }

  let tmp = sin_u1 * sin_sig - cos_u1 * cos_sig * cos_a1
  let lat2 = @math.atan2(
    sin_u1 * cos_sig + cos_u1 * sin_sig * cos_a1,
    (1.0 - f) * @math.hypot(sin_alpha, tmp),
  )
  let lam = @math.atan2(
    sin_sig * sin_a1,
    cos_u1 * cos_sig - sin_u1 * sin_sig * cos_a1,
  )
  let c = f / 16.0 * cos_sq_alpha * (4.0 + f * (4.0 - 3.0 * cos_sq_alpha))
  let l_diff = lam -
    (1.0 - c) *
    f *
    sin_alpha *
    (
      sig +
      c *
      sin_sig *
      (cos_2sig_m + c * cos_sig * (-1.0 + 2.0 * cos_2sig_m * cos_2sig_m))
    )
  let lon2 = lon1 + l_diff
  let azi2 = @math.atan2(sin_alpha, -tmp)
  {
    lon2_deg: wrap_lon_deg(@types.rad_to_deg(lon2)),
    lat2_deg: @types.rad_to_deg(lat2),
    azi2_deg: norm_azimuth_deg(azi2),
  }
}

///|
/// WGS84 convenience wrappers.
pub fn inverse_wgs84(
  lon1_deg : Double,
  lat1_deg : Double,
  lon2_deg : Double,
  lat2_deg : Double,
) -> GeodesicInverse {
  inverse(lon1_deg, lat1_deg, lon2_deg, lat2_deg, @types.Ellipsoid::wgs84())
}

///|
pub fn direct_wgs84(
  lon1_deg : Double,
  lat1_deg : Double,
  azi1_deg : Double,
  distance_m : Double,
) -> GeodesicDirect {
  direct(lon1_deg, lat1_deg, azi1_deg, distance_m, @types.Ellipsoid::wgs84())
}

///|
/// Sample `n_segments + 1` points along the shortest ellipsoidal geodesic
/// from `(lon1_deg, lat1_deg)` to `(lon2_deg, lat2_deg)`.
pub fn interpolate_geodesic(
  lon1_deg : Double,
  lat1_deg : Double,
  lon2_deg : Double,
  lat2_deg : Double,
  n_segments : Int32,
  ellps : @types.Ellipsoid,
) -> Array[@types.Coord2D] {
  let steps = if n_segments < 1 { 1 } else { n_segments }
  let inv = inverse(lon1_deg, lat1_deg, lon2_deg, lat2_deg, ellps)
  let pts : Array[@types.Coord2D] = [@types.Coord2D::new(lon1_deg, lat1_deg)]
  for i = 1; i < steps; i = i + 1 {
    let frac = i.to_double() / steps.to_double()
    let d = direct(
      lon1_deg,
      lat1_deg,
      inv.azi1_deg,
      inv.distance_m * frac,
      ellps,
    )
    pts.push(@types.Coord2D::new(d.lon2_deg, d.lat2_deg))
  }
  pts.push(@types.Coord2D::new(lon2_deg, lat2_deg))
  pts
}

///|
/// Generate a closed `n_points`-segment geodesic circle around `(lon_deg, lat_deg)`
/// at exact ellipsoidal surface radius `radius_m` (meters).
pub fn geodesic_circle(
  lon_deg : Double,
  lat_deg : Double,
  radius_m : Double,
  n_points : Int32,
  ellps : @types.Ellipsoid,
) -> Array[@types.Coord2D] {
  let steps = if n_points < 8 { 8 } else { n_points }
  let ring : Array[@types.Coord2D] = []
  for i = 0; i <= steps; i = i + 1 {
    let azi = 360.0 * i.to_double() / steps.to_double()
    let p = direct(lon_deg, lat_deg, azi, radius_m, ellps)
    ring.push(@types.Coord2D::new(p.lon2_deg, p.lat2_deg))
  }
  ring
}

///|
fn isometric_lat(phi : Double, e : Double) -> Double {
  let sin_p = @math.sin(phi)
  let psi = @math.atanh(@projections.clamp_unit(sin_p))
  if e < 1.0e-12 {
    psi
  } else {
    psi - e * @math.atanh(e * sin_p)
  }
}

///|
/// Ellipsoidal Rhumb line (Loxodrome, constant-bearing navigation path) inverse problem.
pub fn rhumb_inverse(
  lon1_deg : Double,
  lat1_deg : Double,
  lon2_deg : Double,
  lat2_deg : Double,
  ellps : @types.Ellipsoid,
) -> GeodesicInverse {
  let lon1 = @types.deg_to_rad(lon1_deg)
  let lat1 = @types.deg_to_rad(lat1_deg)
  let lon2 = @types.deg_to_rad(lon2_deg)
  let lat2 = @types.deg_to_rad(lat2_deg)
  let dlon = @projections.wrap_lon(lon2 - lon1)
  let e = ellps.e2.sqrt()

  let m1 = @projections.meridian_arc(lat1, ellps.a, ellps.e2)
  let m2 = @projections.meridian_arc(lat2, ellps.a, ellps.e2)
  let dm = m2 - m1

  let psi1 = isometric_lat(lat1, e)
  let psi2 = isometric_lat(lat2, e)
  let dpsi = psi2 - psi1

  let azi = @math.atan2(dlon, dpsi)
  let distance_m = if (lat2 - lat1).abs() < 1.0e-11 {
    // Traveling along a parallel of latitude
    let n1 = ellps.a /
      (1.0 - ellps.e2 * @math.sin(lat1) * @math.sin(lat1)).sqrt()
    n1 * @math.cos(lat1) * dlon.abs()
  } else {
    let sec_a = 1.0 / @math.cos(azi)
    (dm * sec_a).abs()
  }
  let azi_deg = norm_azimuth_deg(azi)
  { distance_m, azi1_deg: azi_deg, azi2_deg: azi_deg, }
}

///|
/// Ellipsoidal Rhumb line (Loxodrome) direct problem.
pub fn rhumb_direct(
  lon1_deg : Double,
  lat1_deg : Double,
  azi_deg : Double,
  distance_m : Double,
  ellps : @types.Ellipsoid,
) -> GeodesicDirect raise @types.ProjError {
  let lon1 = @types.deg_to_rad(lon1_deg)
  let lat1 = @types.deg_to_rad(lat1_deg)
  let azi = @types.deg_to_rad(azi_deg)
  let cos_a = @math.cos(azi)
  let sin_a = @math.sin(azi)
  let e = ellps.e2.sqrt()

  let m1 = @projections.meridian_arc(lat1, ellps.a, ellps.e2)
  let m2 = m1 + distance_m * cos_a
  let lat2 = @projections.inv_meridian_arc(m2, ellps.a, ellps.e2)
  let dlon = if cos_a.abs() < 1.0e-11 {
    let n1 = ellps.a /
      (1.0 - ellps.e2 * @math.sin(lat1) * @math.sin(lat1)).sqrt()
    distance_m * sin_a / (n1 * @math.cos(lat1))
  } else {
    let dpsi = isometric_lat(lat2, e) - isometric_lat(lat1, e)
    dpsi * @math.tan(azi)
  }
  let lon2 = lon1 + dlon
  {
    lon2_deg: wrap_lon_deg(@types.rad_to_deg(lon2)),
    lat2_deg: @types.rad_to_deg(lat2),
    azi2_deg: norm_azimuth_deg(azi),
  }
}

///|
/// Sample `n_segments + 1` points along the constant-bearing Rhumb line between two points.
pub fn interpolate_rhumb(
  lon1_deg : Double,
  lat1_deg : Double,
  lon2_deg : Double,
  lat2_deg : Double,
  n_segments : Int32,
  ellps : @types.Ellipsoid,
) -> Array[@types.Coord2D] raise @types.ProjError {
  let steps = if n_segments < 1 { 1 } else { n_segments }
  let inv = rhumb_inverse(lon1_deg, lat1_deg, lon2_deg, lat2_deg, ellps)
  let pts : Array[@types.Coord2D] = [@types.Coord2D::new(lon1_deg, lat1_deg)]
  for i = 1; i < steps; i = i + 1 {
    let frac = i.to_double() / steps.to_double()
    let d = rhumb_direct(
      lon1_deg,
      lat1_deg,
      inv.azi1_deg,
      inv.distance_m * frac,
      ellps,
    )
    pts.push(@types.Coord2D::new(d.lon2_deg, d.lat2_deg))
  }
  pts.push(@types.Coord2D::new(lon2_deg, lat2_deg))
  pts
}

///|
/// Exact ellipsoidal surface area (square meters) of a geographic polygon ring
/// `Array[(lon_deg, lat_deg)]` using authalic latitude mapping and exact spherical excess.
pub fn polygon_area_m2(
  ring : Array[@types.Coord2D],
  ellps : @types.Ellipsoid,
) -> Double {
  let n = ring.length()
  if n < 3 {
    return 0.0
  }
  let e = ellps.e2.sqrt()
  let one_minus_e2 = 1.0 - ellps.e2
  let q_p = @projections.qsfn(1.0, e, one_minus_e2)
  let r_q = ellps.a * (0.5 * q_p).sqrt()

  let mut excess = 0.0
  for i = 0; i < n; i = i + 1 {
    let p1 = ring[i]
    let p2 = ring[(i + 1) % n]
    let lon1 = @types.deg_to_rad(p1.x)
    let lat1 = @types.deg_to_rad(p1.y)
    let lon2 = @types.deg_to_rad(p2.x)
    let lat2 = @types.deg_to_rad(p2.y)
    let b1 = @math.asin(
      @projections.clamp_unit(
        @projections.qsfn(@math.sin(lat1), e, one_minus_e2) / q_p,
      ),
    )
    let b2 = @math.asin(
      @projections.clamp_unit(
        @projections.qsfn(@math.sin(lat2), e, one_minus_e2) / q_p,
      ),
    )
    let dlon = @projections.wrap_lon(lon2 - lon1)
    excess = excess +
      2.0 *
      @math.atan2(
        @math.tan(0.5 * dlon) * @math.sin(0.5 * (b1 + b2)),
        @math.cos(0.5 * (b1 - b2)),
      )
  }
  excess.abs() * r_q * r_q
}

///|
/// Compute the total ellipsoidal perimeter (meters) of a closed geographic polygon ring.
pub fn polygon_perimeter_m(
  ring : Array[@types.Coord2D],
  ellps : @types.Ellipsoid,
) -> Double {
  let n = ring.length()
  if n < 2 {
    return 0.0
  }
  let mut total = 0.0
  for i = 0; i < n; i = i + 1 {
    let p1 = ring[i]
    let p2 = ring[(i + 1) % n]
    total = total + inverse(p1.x, p1.y, p2.x, p2.y, ellps).distance_m
  }
  total
}
