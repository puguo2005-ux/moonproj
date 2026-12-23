///|
/// Local cartographic distortion factors (Snyder pp. 20-26 / PROJ `proj_factors`)
/// computed at a geographic point `(lon_deg, lat_deg)`.
#derive(Debug, Eq)
pub(all) struct DistortionFactors {
  meridional_scale : Double // h: scale along meridian
  parallel_scale : Double // k: scale along parallel
  areal_scale : Double // s: ratio of projected area to true ellipsoidal area
  tissot_a : Double // semi-major axis of Tissot indicatrix (max linear scale)
  tissot_b : Double // semi-minor axis of Tissot indicatrix (min linear scale)
  max_angular_distortion_deg : Double // omega in degrees (0 for conformal projections)
  meridian_convergence_deg : Double // gamma in degrees (grid north vs true north)
  ellipse_angle_rad : Double // orientation angle of Tissot major axis in projected plane
}

///|
fn clamp_unit(v : Double) -> Double {
  if v > 1.0 {
    1.0
  } else if v < -1.0 {
    -1.0
  } else {
    v
  }
}

///|
/// Compute local Tissot indicatrix parameters, scale factors, areal distortion,
/// and meridian convergence for any projected `ProjParams` at `(lon_deg, lat_deg)`.
pub fn compute_factors(
  params : @parser.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
) -> DistortionFactors raise @types.ProjError {
  if lat_deg.abs() >= 89.99 {
    raise @types.ProjError::OutOfDomain(
      "distortion factors require |lat_deg| < 89.99",
    )
  }
  let proj = @projections.Projection::from_params(params)
  if proj.is_geographic() {
    return {
      meridional_scale: 1.0,
      parallel_scale: 1.0,
      areal_scale: 1.0,
      tissot_a: 1.0,
      tissot_b: 1.0,
      max_angular_distortion_deg: 0.0,
      meridian_convergence_deg: 0.0,
      ellipse_angle_rad: 0.0,
    }
  }
  let ellps = params.datum.ellipsoid
  let lon = @types.deg_to_rad(lon_deg)
  let lat = @types.deg_to_rad(lat_deg)
  let h_step = 1.0e-5
  let to_m = params.to_meter

  // Central finite differences in meters per radian
  let p_lon_p = proj.forward(lon + h_step, lat)
  let p_lon_m = proj.forward(lon - h_step, lat)
  let p_lat_p = proj.forward(lon, lat + h_step)
  let p_lat_m = proj.forward(lon, lat - h_step)

  let inv_2h = to_m / (2.0 * h_step)
  let x_l = (p_lon_p.x - p_lon_m.x) * inv_2h
  let y_l = (p_lon_p.y - p_lon_m.y) * inv_2h
  let x_p = (p_lat_p.x - p_lat_m.x) * inv_2h
  let y_p = (p_lat_p.y - p_lat_m.y) * inv_2h

  // Ellipsoidal radii of curvature at latitude phi
  let sin_p = @math.sin(lat)
  let cos_p = @math.cos(lat)
  let om = 1.0 - ellps.e2 * sin_p * sin_p
  let sqrt_om = om.sqrt()
  let n_rad = ellps.a / sqrt_om
  let m_rad = ellps.a * (1.0 - ellps.e2) / (om * sqrt_om)
  let r_par = n_rad * cos_p

  // Scale factors along meridian (h) and parallel (k), and areal scale (s)
  let h = @math.hypot(x_p, y_p) / m_rad
  let k = @math.hypot(x_l, y_l) / r_par
  let det = (x_l * y_p - x_p * y_l).abs()
  let s = det / (m_rad * r_par)

  // Tissot indicatrix semi-axes (a >= b)
  let sum_sq = h * h + k * k
  let ap = (sum_sq + 2.0 * s).sqrt()
  let bp_sq = sum_sq - 2.0 * s
  let bp = (if bp_sq < 0.0 { 0.0 } else { bp_sq }).sqrt()
  let tissot_a = 0.5 * (ap + bp)
  let tissot_b = 0.5 * (ap - bp)

  // Maximum angular distortion omega = 2 * asin((a - b) / (a + b))
  let omega_rad = if tissot_a + tissot_b < 1.0e-15 {
    0.0
  } else {
    2.0 * @math.asin(clamp_unit((tissot_a - tissot_b) / (tissot_a + tissot_b)))
  }

  // Meridian convergence gamma = atan2(dx/dphi, dy/dphi)
  let gamma_rad = @math.atan2(x_p, y_p)

  // Principal axis orientation of J * J^T in projected (x, y) plane
  // Jacobian wrt local orthonormal EN frame:
  // J = [[x_l / r_par, x_p / m_rad], [y_l / r_par, y_p / m_rad]]
  let j00 = x_l / r_par
  let j01 = x_p / m_rad
  let j10 = y_l / r_par
  let j11 = y_p / m_rad
  let g00 = j00 * j00 + j01 * j01
  let g11 = j10 * j10 + j11 * j11
  let g01 = j00 * j10 + j01 * j11
  let ellipse_angle_rad = 0.5 * @math.atan2(2.0 * g01, g00 - g11)

  {
    meridional_scale: h,
    parallel_scale: k,
    areal_scale: s,
    tissot_a,
    tissot_b,
    max_angular_distortion_deg: @types.rad_to_deg(omega_rad),
    meridian_convergence_deg: @types.rad_to_deg(gamma_rad),
    ellipse_angle_rad,
  }
}

///|
/// Sample an `n_points`-vertex closed polygon representing the Tissot indicatrix
/// ellipse in projected CRS units around `(lon_deg, lat_deg)` with base radius `radius_m` (meters).
pub fn sample_tissot_ellipse(
  params : @parser.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
  radius_m : Double,
  n_points : Int32,
) -> Array[@types.Coord2D] raise @types.ProjError {
  let steps = if n_points < 8 { 8 } else { n_points }
  let proj = @projections.Projection::from_params(params)
  let center = proj.forward_deg(lon_deg, lat_deg)
  let f = compute_factors(params, lon_deg, lat_deg)
  let rx = radius_m * f.tissot_a / params.to_meter
  let ry = radius_m * f.tissot_b / params.to_meter
  let cos_a = @math.cos(f.ellipse_angle_rad)
  let sin_a = @math.sin(f.ellipse_angle_rad)
  let out : Array[@types.Coord2D] = []
  for i = 0; i <= steps; i = i + 1 {
    let t = @types.TWO_PI * i.to_double() / steps.to_double()
    let lx = rx * @math.cos(t)
    let ly = ry * @math.sin(t)
    let px = center.x + lx * cos_a - ly * sin_a
    let py = center.y + lx * sin_a + ly * cos_a
    out.push(@types.Coord2D::new(px, py))
  }
  out
}
