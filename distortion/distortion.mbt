///|
/// Local cartographic distortion factors (Snyder pp. 20-26 / Tissot Indicatrix)
/// and Airy-Kavrayskiy Regional Distortion Auditing & Automatic Projection Selection Engine.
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
/// Regional cartographic distortion audit summary computed via cos(phi) area-weighted
/// Airy-Kavrayskiy numerical integration over a geographic bounding box.
#derive(Debug, Eq)
pub(all) struct RegionAudit {
  proj_id : String
  proj_name : String
  category : String
  sample_count : Int32
  coverage_pct : Double
  airy_kavrayskiy_rms : Double
  rms_area_log2 : Double
  rms_angular_deg : Double
  max_area_ratio : Double
  max_angular_deg : Double
  score : Double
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
fn projection_meta(id : String) -> (String, String) {
  match id {
    "eqearth" => ("Equal Earth", "equal-area")
    "wintri" => ("Winkel Tripel", "compromise")
    "natearth" => ("Natural Earth", "compromise")
    "natearth2" => ("Natural Earth II", "compromise")
    "spilhaus" => ("Spilhaus World Ocean", "conformal")
    "kav7" => ("Kavrayskiy VII", "compromise")
    "robin" => ("Robinson", "compromise")
    "goode" => ("Goode Homolosine", "interrupted")
    "hammer" => ("Hammer", "equal-area")
    "aitoff" => ("Aitoff", "compromise")
    "moll" => ("Mollweide", "equal-area")
    "eck4" => ("Eckert IV", "equal-area")
    "sinu" => ("Sinusoidal", "equal-area")
    "vandg" => ("Van der Grinten", "compromise")
    "aea" => ("Albers Equal Area", "equal-area")
    "lcc" => ("Lambert Conformal Conic", "conformal")
    "eqdc" => ("Equidistant Conic", "compromise")
    "poly" => ("American Polyconic", "compromise")
    "laea" => ("Lambert Azimuthal EA", "azimuthal")
    "aeqd" => ("Azimuthal Equidistant", "azimuthal")
    "stere" => ("Stereographic", "conformal")
    "ortho" => ("Orthographic 3D", "azimuthal")
    "gnom" => ("Gnomonic", "azimuthal")
    "merc" => ("Mercator", "conformal")
    "tmerc" => ("Transverse Mercator", "conformal")
    "cea" => ("Cylindrical Equal Area", "equal-area")
    "eqc" => ("Equirectangular", "compromise")
    "cass" => ("Cassini-Soldner", "compromise")
    _ => (id, "compromise")
  }
}

///|
/// High-performance local Tissot indicatrix & distortion computation using a pre-constructed
/// `CartoProjection` (avoids rebuilding projection & 3-axis rotation matrices on every grid point).
pub fn compute_factors_with(
  cproj : @projections.CartoProjection,
  params : @types.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
) -> DistortionFactors raise @types.ProjError {
  if lat_deg.is_nan() ||
    lon_deg.is_nan() ||
    lat_deg.is_inf() ||
    lon_deg.is_inf() ||
    lat_deg.abs() >= 89.95 {
    raise @types.ProjError::OutOfDomain(
      "distortion factors require finite coords with |lat_deg| < 89.95",
    )
  }
  if cproj.proj.is_geographic() {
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
  let lat = @types.deg_to_rad(lat_deg)
  let h_rad = 1.0e-5
  let h_deg = @types.rad_to_deg(h_rad)
  let to_m = params.to_meter

  // Central finite differences in meters per radian (supports 3-axis spherical rotation!)
  let p_lon_p = cproj.forward_deg(lon_deg + h_deg, lat_deg)
  let p_lon_m = cproj.forward_deg(lon_deg - h_deg, lat_deg)
  let p_lat_p = cproj.forward_deg(lon_deg, lat_deg + h_deg)
  let p_lat_m = cproj.forward_deg(lon_deg, lat_deg - h_deg)

  // Reject discontinuity seams (e.g. antimeridian or Goode lobe cuts)
  let dx_lon = p_lon_p.x - p_lon_m.x
  let dy_lon = p_lon_p.y - p_lon_m.y
  let dx_lat = p_lat_p.x - p_lat_m.x
  let dy_lat = p_lat_p.y - p_lat_m.y
  let jump_limit = 0.05 * ellps.a / to_m
  if dx_lon.abs() > jump_limit ||
    dy_lon.abs() > jump_limit ||
    dx_lat.abs() > jump_limit ||
    dy_lat.abs() > jump_limit {
    raise @types.ProjError::OutOfDomain("point sits on projection seam or cut")
  }

  let inv_2h = to_m / (2.0 * h_rad)
  let x_l = dx_lon * inv_2h
  let y_l = dy_lon * inv_2h
  let x_p = dx_lat * inv_2h
  let y_p = dy_lat * inv_2h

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
  if h.is_nan() || k.is_nan() || s.is_nan() || s <= 1.0e-12 || s > 1.0e6 {
    raise @types.ProjError::OutOfDomain("degenerate distortion Jacobian")
  }

  // Tissot indicatrix semi-axes (a >= b)
  let sum_sq = h * h + k * k
  let ap = (sum_sq + 2.0 * s).sqrt()
  let bp_sq = sum_sq - 2.0 * s
  let bp = (if bp_sq < 0.0 { 0.0 } else { bp_sq }).sqrt()
  let tissot_a = 0.5 * (ap + bp)
  let tissot_b = 0.5 * (ap - bp)
  if tissot_b <= 1.0e-12 {
    raise @types.ProjError::OutOfDomain("singular Tissot minor axis")
  }

  // Maximum angular distortion omega = 2 * asin((a - b) / (a + b))
  let omega_rad = if tissot_a + tissot_b < 1.0e-15 {
    0.0
  } else {
    2.0 * @math.asin(clamp_unit((tissot_a - tissot_b) / (tissot_a + tissot_b)))
  }

  // Meridian convergence gamma = atan2(dx/dphi, dy/dphi)
  let gamma_rad = @math.atan2(x_p, y_p)

  // Principal axis orientation of J * J^T in projected (x, y) plane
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
/// Compute local Tissot indicatrix parameters, scale factors, areal distortion,
/// and meridian convergence for any `ProjParams` (including 3-axis oblique rotation!)
/// at `(lon_deg, lat_deg)`.
pub fn compute_factors(
  params : @types.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
) -> DistortionFactors raise @types.ProjError {
  let cproj = @projections.CartoProjection::from_params(params)
  compute_factors_with(cproj, params, lon_deg, lat_deg)
}

///|
/// Sample an `n_points`-vertex closed polygon representing the Tissot indicatrix
/// ellipse in projected CRS units around `(lon_deg, lat_deg)` with base radius `radius_m` (meters).
pub fn sample_tissot_ellipse_with(
  cproj : @projections.CartoProjection,
  params : @types.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
  radius_m : Double,
  n_points : Int32,
) -> Array[@types.Coord2D] raise @types.ProjError {
  let steps = if n_points < 8 { 8 } else { n_points }
  let center = cproj.forward_deg(lon_deg, lat_deg)
  let f = compute_factors_with(cproj, params, lon_deg, lat_deg)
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

///|
/// Sample an `n_points`-vertex closed polygon representing the Tissot indicatrix
/// ellipse in projected CRS units around `(lon_deg, lat_deg)` with base radius `radius_m` (meters).
pub fn sample_tissot_ellipse(
  params : @types.ProjParams,
  lon_deg : Double,
  lat_deg : Double,
  radius_m : Double,
  n_points : Int32,
) -> Array[@types.Coord2D] raise @types.ProjError {
  let cproj = @projections.CartoProjection::from_params(params)
  sample_tissot_ellipse_with(
    cproj, params, lon_deg, lat_deg, radius_m, n_points,
  )
}

///|
/// Audit a single projection across a geographic bounding box `[lon_min, lon_max] × [lat_min, lat_max]`
/// using cos(phi) area-weighted Airy-Kavrayskiy numerical integration:
///   `E_AK = sqrt( (1 / W) * sum( w_i * 0.5 * (ln^2(a_i) + ln^2(b_i)) ) )`
/// Also computes area-weighted RMS `|log2(s)|`, RMS `omega_deg`, worst-case distortion ratios,
/// domain coverage %, and a normalized 0..100 quality score.
pub fn audit_region(
  params : @types.ProjParams,
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
  step_deg~ : Double = 10.0,
) -> RegionAudit {
  let (proj_name, category) = projection_meta(params.proj)
  let step = if step_deg < 1.0 { 1.0 } else { step_deg }
  let lo0 = @types.clamp(lon_min, -179.5, 179.5)
  let lo1 = @types.clamp(lon_max, -179.5, 179.5)
  let la0 = @types.clamp(lat_min, -85.0, 85.0)
  let la1 = @types.clamp(lat_max, -85.0, 85.0)
  let min_lon = if lo0 <= lo1 { lo0 } else { lo1 }
  let max_lon = if lo0 <= lo1 { lo1 } else { lo0 }
  let min_lat = if la0 <= la1 { la0 } else { la1 }
  let max_lat = if la0 <= la1 { la1 } else { la0 }

  let mut total_w = 0.0
  let mut valid_w = 0.0
  let mut sum_ak2 = 0.0
  let mut sum_log2s2 = 0.0
  let mut sum_omega2 = 0.0
  let mut max_area_ratio = 1.0
  let mut max_angular_deg = 0.0
  let mut valid_count = 0
  let ln2 = @math.ln(2.0)

  let cproj_opt : @projections.CartoProjection? = Some(
    @projections.CartoProjection::from_params(params),
  ) catch {
    _ => None
  }
  let cproj = match cproj_opt {
    Some(cp) => cp
    None =>
      return {
        proj_id: params.proj,
        proj_name,
        category,
        sample_count: 0,
        coverage_pct: 0.0,
        airy_kavrayskiy_rms: 99.0,
        rms_area_log2: 99.0,
        rms_angular_deg: 180.0,
        max_area_ratio: 999.0,
        max_angular_deg: 180.0,
        score: 0.0,
      }
  }

  let mut lat = min_lat + 0.5 * step
  if lat > max_lat {
    lat = 0.5 * (min_lat + max_lat)
  }
  while lat <= max_lat + 1.0e-6 {
    let w = @math.cos(@types.deg_to_rad(lat)).max(0.01)
    let mut lon = min_lon + 0.5 * step
    if lon > max_lon {
      lon = 0.5 * (min_lon + max_lon)
    }
    while lon <= max_lon + 1.0e-6 {
      total_w = total_w + w
      let res : DistortionFactors? = Some(
        compute_factors_with(cproj, params, lon, lat),
      ) catch {
        _ => None
      }
      match res {
        Some(f) =>
          // Guard extreme blow-ups (e.g. near poles on Mercator/Gnomonic)
          if f.tissot_a > 1.0e-4 &&
            f.tissot_b > 1.0e-4 &&
            f.tissot_a < 100.0 &&
            f.tissot_b < 100.0 {
            let lna = @math.ln(f.tissot_a)
            let lnb = @math.ln(f.tissot_b)
            let ak2 = 0.5 * (lna * lna + lnb * lnb)
            let log2s = @math.ln(f.areal_scale.max(1.0e-9)) / ln2
            sum_ak2 = sum_ak2 + w * ak2
            sum_log2s2 = sum_log2s2 + w * log2s * log2s
            sum_omega2 = sum_omega2 +
              w * f.max_angular_distortion_deg * f.max_angular_distortion_deg
            let ratio = if f.areal_scale >= 1.0 {
              f.areal_scale
            } else {
              1.0 / f.areal_scale.max(1.0e-9)
            }
            if ratio > max_area_ratio {
              max_area_ratio = ratio
            }
            if f.max_angular_distortion_deg > max_angular_deg {
              max_angular_deg = f.max_angular_distortion_deg
            }
            valid_w = valid_w + w
            valid_count = valid_count + 1
          }
        None => ()
      }
      lon = lon + step
    }
    lat = lat + step
  }

  if valid_count == 0 || valid_w <= 1.0e-12 {
    return {
      proj_id: params.proj,
      proj_name,
      category,
      sample_count: 0,
      coverage_pct: 0.0,
      airy_kavrayskiy_rms: 99.0,
      rms_area_log2: 99.0,
      rms_angular_deg: 180.0,
      max_area_ratio: 999.0,
      max_angular_deg: 180.0,
      score: 0.0,
    }
  }

  let coverage_pct = (valid_w / total_w.max(1.0e-12) * 100.0).min(100.0)
  let ak_rms = (sum_ak2 / valid_w).sqrt()
  let rms_area_log2 = (sum_log2s2 / valid_w).sqrt()
  let rms_angular_deg = (sum_omega2 / valid_w).sqrt()
  let cov_factor = coverage_pct / 100.0
  // Exponential Airy-Kavrayskiy quality score (0..100) weighted by domain coverage^2
  let score = 100.0 * @math.exp(-1.55 * ak_rms) * cov_factor * cov_factor

  {
    proj_id: params.proj,
    proj_name,
    category,
    sample_count: valid_count,
    coverage_pct,
    airy_kavrayskiy_rms: ak_rms,
    rms_area_log2,
    rms_angular_deg,
    max_area_ratio,
    max_angular_deg,
    score,
  }
}

///|
/// Build region-optimal `ProjParams` for a candidate projection ID given a bounding box.
/// Applies Snyder's 1/6 & 5/6 standard-parallel rule for conic projections and region centroid
/// for azimuthal/cylindrical/global projections.
pub fn optimal_params_for_region(
  proj_id : String,
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
) -> @types.ProjParams {
  let c_lon = 0.5 * (lon_min + lon_max)
  let c_lat = 0.5 * (lat_min + lat_max)
  let dlat = (lat_max - lat_min).abs()
  let span_lon = (lon_max - lon_min).abs()
  let is_global = span_lon >= 240.0 && dlat >= 110.0
  match proj_id {
    "aea" | "lcc" | "eqdc" => {
      // Snyder 1/6 and 5/6 standard parallels (avoid symmetric zero sum on equator)
      let p1 = @types.clamp(lat_min + dlat / 6.0, -75.0, 75.0)
      let p2 = @types.clamp(lat_max - dlat / 6.0, -75.0, 75.0)
      let (lat_1, lat_2) = if (p1 + p2).abs() < 2.0 {
        (p1 + 3.0, p2 + 3.0)
      } else {
        (p1, p2)
      }
      @types.ProjParams::new(proj_id, lon_0=c_lon, lat_0=c_lat, lat_1~, lat_2~)
    }
    "laea" | "aeqd" | "stere" | "ortho" | "gnom" =>
      @types.ProjParams::new(proj_id, lon_0=c_lon, lat_0=c_lat)
    "cea" => {
      let lts = if is_global { 30.0 } else { c_lat.abs().min(60.0) }
      @types.ProjParams::new(proj_id, lon_0=c_lon, lat_ts=lts)
    }
    "goode" => @types.ProjParams::new(proj_id, lon_0=0.0)
    _ =>
      @types.ProjParams::new(proj_id, lon_0=if is_global { 0.0 } else { c_lon })
  }
}

///|
fn objective_cost(a : RegionAudit, priority : String) -> Double {
  let cov_penalty = if a.coverage_pct < 98.0 {
    (100.0 - a.coverage_pct) * 0.15
  } else {
    0.0
  }
  match priority {
    "equal-area" => a.rms_area_log2 * 5.0 + a.airy_kavrayskiy_rms + cov_penalty
    "conformal" =>
      a.rms_angular_deg / 12.0 * 4.0 + a.airy_kavrayskiy_rms + cov_penalty
    _ => a.airy_kavrayskiy_rms + cov_penalty
  }
}

///|
/// Automatically audit and rank candidate projections for any geographic region
/// (`priority`: `"balanced"` = Airy-Kavrayskiy RMS, `"equal-area"`, or `"conformal"`).
/// Returns sorted array from best (lowest distortion / highest score) to worst.
pub fn rank_projections_for_region(
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
  step_deg~ : Double = 12.0,
  priority~ : String = "balanced",
) -> Array[RegionAudit] {
  let candidates = [
    "wintri", "natearth", "kav7", "eqearth", "robin", "goode", "hammer", "aitoff",
    "moll", "eck4", "sinu", "aea", "lcc", "eqdc", "laea", "aeqd", "stere", "merc",
    "cea", "eqc", "vandg",
  ]
  let results : Array[RegionAudit] = []
  for i = 0; i < candidates.length(); i = i + 1 {
    let pid = candidates[i]
    let params = optimal_params_for_region(
      pid, lon_min, lat_min, lon_max, lat_max,
    )
    let audit = audit_region(
      params,
      lon_min,
      lat_min,
      lon_max,
      lat_max,
      step_deg~,
    )
    results.push(audit)
  }
  // Insertion sort by objective cost (ascending)
  let n = results.length()
  for i = 1; i < n; i = i + 1 {
    let key = results[i]
    let key_cost = objective_cost(key, priority)
    let mut j = i - 1
    while j >= 0 && objective_cost(results[j], priority) > key_cost {
      results[j + 1] = results[j]
      j = j - 1
    }
    results[j + 1] = key
  }
  results
}
