///|
/// Auto-Cartographer: Polygon-Masked Airy-Kavrayskiy Distortion Integrator &
/// Automatic Oblique / Conic Projection Parameter Optimizer.
///
/// Unlike coarse rectangular bounding-box scoring, this module:
/// 1. Evaluates cos(phi) area-weighted Airy-Kavrayskiy numerical integration strictly
///    over sample points inside an arbitrary geographic study polygon (e.g. slanted
///    countries like Japan, Italy, Chile, New Zealand, or transcontinental corridors).
/// 2. Computes the polygon's spherical centroid & PCA principal bearing, then runs
///    deterministic multi-start coordinate pattern search over `(lon_0, lat_0, gamma)`
///    (or `(lon_0, lat_1, lat_2)` for conic projections) to minimize regional distortion.

///|
/// Result of automatic projection parameter optimization over a study polygon.
#derive(Debug, Eq)
pub(all) struct OptimizedProjection {
  proj_id : String
  proj_name : String
  baseline_params : @types.ProjParams
  optimal_params : @types.ProjParams
  baseline_ak_rms : Double
  optimal_ak_rms : Double
  improvement_pct : Double
  baseline_max_angle : Double
  optimal_max_angle : Double
  baseline_max_area : Double
  optimal_max_area : Double
  sample_count : Int32
  evaluations : Int32
}

///|
fn point_in_poly_deg(
  lon : Double,
  lat : Double,
  ring : Array[@types.Coord2D],
) -> Bool {
  let n = ring.length()
  if n < 3 {
    return false
  }
  let mut inside = false
  let mut j = n - 1
  for i = 0; i < n; i = i + 1 {
    let xi = ring[i].x
    let yi = ring[i].y
    let xj = ring[j].x
    let yj = ring[j].y
    let cross = (yi > lat) != (yj > lat) &&
      lon < (xj - xi) * (lat - yi) / (yj - yi + 1.0e-18) + xi
    if cross {
      inside = !inside
    }
    j = i
  }
  inside
}

///|
/// Generate area-representative `(lon, lat)` sample points strictly inside `polygon_ring`,
/// falling back to polygon vertices + centroid if the polygon is narrower than `step_deg`.
fn sample_polygon_points(
  polygon_ring : Array[@types.Coord2D],
  step_deg : Double,
) -> Array[@types.Coord2D] {
  if polygon_ring.length() < 3 {
    return []
  }
  let mut lo_min = 1.0e9
  let mut lo_max = -1.0e9
  let mut la_min = 1.0e9
  let mut la_max = -1.0e9
  let mut sum_lo = 0.0
  let mut sum_la = 0.0
  for i = 0; i < polygon_ring.length(); i = i + 1 {
    let p = polygon_ring[i]
    if p.x < lo_min {
      lo_min = p.x
    }
    if p.x > lo_max {
      lo_max = p.x
    }
    if p.y < la_min {
      la_min = p.y
    }
    if p.y > la_max {
      la_max = p.y
    }
    sum_lo = sum_lo + p.x
    sum_la = sum_la + p.y
  }
  let safe_lo0 = lo_min.max(-180.0)
  let safe_lo1 = lo_max.min(180.0)
  let safe_la0 = la_min.max(-85.0)
  let safe_la1 = la_max.min(85.0)
  let step = if step_deg < 0.5 { 0.5 } else { step_deg }

  let pts : Array[@types.Coord2D] = []
  let mut lat = safe_la0 + 0.5 * step
  while lat <= safe_la1 + 1.0e-6 {
    let mut lon = safe_lo0 + 0.5 * step
    while lon <= safe_lo1 + 1.0e-6 {
      if point_in_poly_deg(lon, lat, polygon_ring) {
        pts.push(@types.Coord2D::new(lon, lat))
      }
      lon = lon + step
    }
    lat = lat + step
  }
  // If polygon is very slender/small relative to `step`, include midpoint samples along interior
  if pts.length() < 6 {
    let c_lo = sum_lo / polygon_ring.length().to_double()
    let c_la = sum_la / polygon_ring.length().to_double()
    pts.push(@types.Coord2D::new(c_lo, c_la.max(-85.0).min(85.0)))
    for i = 0; i < polygon_ring.length(); i = i + 1 {
      let p = polygon_ring[i]
      // Pull vertex slightly inward toward centroid so boundary points sit cleanly inside
      let ilo = p.x + 0.12 * (c_lo - p.x)
      let ila = (p.y + 0.12 * (c_la - p.y)).max(-85.0).min(85.0)
      pts.push(@types.Coord2D::new(ilo, ila))
    }
  }
  pts
}

///|
/// Evaluate cos(phi) area-weighted Airy-Kavrayskiy distortion over a pre-sampled point set.
fn audit_sample_points(
  params : @types.ProjParams,
  pts : Array[@types.Coord2D],
) -> RegionAudit {
  let (name, cat) = projection_meta(params.proj)
  let total = pts.length()
  let mut valid = 0
  let mut w_sum = 0.0
  let mut ak_sum = 0.0
  let mut area_log2_sum = 0.0
  let mut ang_sq_sum = 0.0
  let mut max_area_ratio = 1.0
  let mut max_ang = 0.0
  let inv_ln2 = 1.0 / @math.ln(2.0)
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
        proj_name: name,
        category: cat,
        sample_count: 0,
        coverage_pct: 0.0,
        airy_kavrayskiy_rms: 9.99,
        rms_area_log2: 9.99,
        rms_angular_deg: 180.0,
        max_area_ratio: 1.0,
        max_angular_deg: 180.0,
        score: 0.0,
      }
  }

  for i = 0; i < total; i = i + 1 {
    let pt = pts[i]
    let w = @math.cos(@types.deg_to_rad(pt.y)).abs().max(0.01)
    try {
      let f = compute_factors_with(cproj, params, pt.x, pt.y)
      if f.tissot_a > 1.0e-6 &&
        f.tissot_b > 1.0e-6 &&
        f.tissot_a < 1.0e3 &&
        f.tissot_b < 1.0e3 {
        let ln_a = @math.ln(f.tissot_a)
        let ln_b = @math.ln(f.tissot_b)
        let ak2 = 0.5 * (ln_a * ln_a + ln_b * ln_b)
        let area_l2 = @math.ln(f.areal_scale.max(1.0e-6)) * inv_ln2
        w_sum = w_sum + w
        ak_sum = ak_sum + w * ak2
        area_log2_sum = area_log2_sum + w * area_l2 * area_l2
        ang_sq_sum = ang_sq_sum +
          w * f.max_angular_distortion_deg * f.max_angular_distortion_deg
        let ar = if f.areal_scale >= 1.0 {
          f.areal_scale
        } else {
          1.0 / f.areal_scale.max(1.0e-6)
        }
        if ar > max_area_ratio {
          max_area_ratio = ar
        }
        if f.max_angular_distortion_deg > max_ang {
          max_ang = f.max_angular_distortion_deg
        }
        valid = valid + 1
      }
    } catch {
      _ => ()
    }
  }
  let coverage = if total > 0 {
    100.0 * valid.to_double() / total.to_double()
  } else {
    0.0
  }
  let ak_rms = if w_sum > 0.0 { (ak_sum / w_sum).sqrt() } else { 9.99 }
  let rms_area = if w_sum > 0.0 { (area_log2_sum / w_sum).sqrt() } else { 9.99 }
  let rms_ang = if w_sum > 0.0 { (ang_sq_sum / w_sum).sqrt() } else { 180.0 }
  let raw_score = 100.0 * @math.exp(-1.5 * ak_rms) * (coverage / 100.0)
  {
    proj_id: params.proj,
    proj_name: name,
    category: cat,
    sample_count: valid.to_int(),
    coverage_pct: coverage,
    airy_kavrayskiy_rms: ak_rms,
    rms_area_log2: rms_area,
    rms_angular_deg: rms_ang,
    max_area_ratio,
    max_angular_deg: max_ang,
    score: raw_score.max(0.0).min(100.0),
  }
}

///|
/// Audit cartographic distortion strictly inside an arbitrary geographic study polygon
/// using cos(phi) area-weighted Airy-Kavrayskiy numerical integration.
pub fn audit_polygon_region(
  params : @types.ProjParams,
  polygon_ring : Array[@types.Coord2D],
  step_deg~ : Double = 2.0,
) -> RegionAudit {
  let pts = sample_polygon_points(polygon_ring, step_deg)
  audit_sample_points(params, pts)
}

///|
/// Compute the centroid `(c_lon, c_lat)`, bounding latitudes `(la_min, la_max)`,
/// and PCA principal axis angle (degrees from East) of a point set.
fn polygon_principal_frame(
  pts : Array[@types.Coord2D],
) -> (Double, Double, Double, Double, Double) {
  let n = pts.length()
  if n == 0 {
    return (0.0, 0.0, -30.0, 30.0, 0.0)
  }
  let mut w_tot = 0.0
  let mut s_lo = 0.0
  let mut s_la = 0.0
  let mut la_min = 90.0
  let mut la_max = -90.0
  for i = 0; i < n; i = i + 1 {
    let p = pts[i]
    let w = @math.cos(@types.deg_to_rad(p.y)).abs().max(0.05)
    w_tot = w_tot + w
    s_lo = s_lo + w * p.x
    s_la = s_la + w * p.y
    if p.y < la_min {
      la_min = p.y
    }
    if p.y > la_max {
      la_max = p.y
    }
  }
  let c_lo = s_lo / w_tot
  let c_la = (s_la / w_tot).max(-82.0).min(82.0)
  let cos_c = @math.cos(@types.deg_to_rad(c_la)).abs().max(0.1)

  // Weighted 2x2 covariance in local tangent plane (dx = dlon*cos(c_la), dy = dlat)
  let mut cxx = 0.0
  let mut cxy = 0.0
  let mut cyy = 0.0
  for i = 0; i < n; i = i + 1 {
    let dx = (pts[i].x - c_lo) * cos_c
    let dy = pts[i].y - c_la
    cxx = cxx + dx * dx
    cxy = cxy + dx * dy
    cyy = cyy + dy * dy
  }
  // Principal axis inclination theta in [-90°, 90°]: tan(2*theta) = 2*cxy / (cxx - cyy)
  let theta_deg = 0.5 * @types.rad_to_deg(@math.atan2(2.0 * cxy, cxx - cyy))
  (c_lo, c_la, la_min, la_max, theta_deg)
}

///|
fn objective_for_audit(a : RegionAudit) -> Double {
  if a.coverage_pct < 92.0 {
    a.airy_kavrayskiy_rms + 0.05 * (100.0 - a.coverage_pct)
  } else {
    a.airy_kavrayskiy_rms
  }
}

///|
/// Automatically optimize projection parameters (`(lon_0, lat_0, gamma)` for oblique-capable
/// projections, or `(lon_0, lat_1, lat_2)` for conic projections) to minimize polygon-masked
/// Airy-Kavrayskiy distortion over any study region (such as slanted islands, countries, or
/// transcontinental corridors).
pub fn optimize_projection_for_polygon(
  proj_id : String,
  polygon_ring : Array[@types.Coord2D],
  step_deg~ : Double = 2.0,
) -> OptimizedProjection {
  let pts = sample_polygon_points(polygon_ring, step_deg)
  let (c_lo, c_la, la_min, la_max, pca_deg) = polygon_principal_frame(pts)
  let (pname, _) = projection_meta(proj_id)
  let is_conic = match proj_id {
    "aea" | "lcc" | "eqdc" => true
    _ => false
  }
  let is_az = match proj_id {
    "laea" | "aeqd" | "stere" | "ortho" | "gnom" => true
    _ => false
  }

  // Standard upright baseline (what a conventional GIS user gets without oblique optimization)
  let baseline_params = if is_conic {
    let span = (la_max - la_min).max(4.0)
    let p1 = (la_min + span / 6.0).max(-80.0).min(80.0)
    let p2 = (la_max - span / 6.0).max(-80.0).min(80.0)
    @types.ProjParams::new(proj_id, lon_0=c_lo, lat_0=c_la, lat_1=p1, lat_2=p2)
  } else if is_az {
    @types.ProjParams::new(proj_id, lon_0=c_lo, lat_0=c_la, gamma=0.0)
  } else {
    @types.ProjParams::new(proj_id, lon_0=c_lo, lat_0=0.0, gamma=0.0)
  }

  let base_audit = audit_sample_points(baseline_params, pts)
  let mut best_params = baseline_params
  let mut best_audit = base_audit
  let mut best_obj = objective_for_audit(base_audit)
  let mut evals = 1

  if is_conic {
    // Refine `(lon_0, lat_1, lat_2)` around Snyder 1/6–5/6 via coordinate pattern search
    let mut lo = baseline_params.lon_0
    let mut l1 = match baseline_params.lat_1 {
      Some(v) => v
      None => la_min + 2.0
    }
    let mut l2 = match baseline_params.lat_2 {
      Some(v) => v
      None => la_max - 2.0
    }
    let steps = [4.0, 1.5, 0.5]
    for s = 0; s < steps.length(); s = s + 1 {
      let st = steps[s]
      let dirs : Array[(Double, Double, Double)] = [
        (st, 0.0, 0.0),
        (-st, 0.0, 0.0),
        (0.0, st, 0.0),
        (0.0, -st, 0.0),
        (0.0, 0.0, st),
        (0.0, 0.0, -st),
        (0.0, st, -st),
        (0.0, -st, st),
      ]
      for d = 0; d < dirs.length(); d = d + 1 {
        let (dlo, dl1, dl2) = dirs[d]
        let nlo = @types.wrap_lon_deg(lo + dlo)
        let nl1 = (l1 + dl1).max(-80.0).min(80.0)
        let nl2 = (l2 + dl2).max(-80.0).min(80.0)
        if (nl1 + nl2).abs() < 1.5 {
          continue
        }
        let cand = @types.ProjParams::new(
          proj_id,
          lon_0=nlo,
          lat_0=c_la,
          lat_1=nl1,
          lat_2=nl2,
        )
        let ca = audit_sample_points(cand, pts)
        evals = evals + 1
        let obj = objective_for_audit(ca)
        if obj < best_obj - 1.0e-7 {
          best_obj = obj
          best_params = cand
          best_audit = ca
          lo = nlo
          l1 = nl1
          l2 = nl2
        }
      }
    }
  } else {
    // Stage 1: Multi-start over PCA principal axis + coarse roll sweep centered at `(c_lo, c_la)`
    let gamma_seeds = [
      0.0,
      pca_deg,
      -pca_deg,
      @types.wrap_lon_deg(pca_deg + 90.0),
      @types.wrap_lon_deg(pca_deg - 90.0),
      -60.0,
      -30.0,
      30.0,
      60.0,
    ]
    for g = 0; g < gamma_seeds.length(); g = g + 1 {
      let gam = @types.wrap_lon_deg(gamma_seeds[g])
      let cand = @types.ProjParams::new(
        proj_id,
        lon_0=c_lo,
        lat_0=c_la,
        gamma=gam,
      )
      let ca = audit_sample_points(cand, pts)
      evals = evals + 1
      let obj = objective_for_audit(ca)
      if obj < best_obj - 1.0e-7 {
        best_obj = obj
        best_params = cand
        best_audit = ca
      }
    }

    // Stage 2: Coordinate pattern search refinement on `(lon_0, lat_0, gamma)`
    let mut lo = best_params.lon_0
    let mut la = best_params.lat_0
    let mut gm = best_params.gamma
    let steps = [10.0, 3.5, 1.0]
    for s = 0; s < steps.length(); s = s + 1 {
      let st = steps[s]
      let dirs : Array[(Double, Double, Double)] = [
        (0.0, 0.0, st),
        (0.0, 0.0, -st),
        (0.0, st * 0.5, 0.0),
        (0.0, -st * 0.5, 0.0),
        (st * 0.5, 0.0, 0.0),
        (-st * 0.5, 0.0, 0.0),
      ]
      for d = 0; d < dirs.length(); d = d + 1 {
        let (dlo, dla, dgm) = dirs[d]
        let nlo = @types.wrap_lon_deg(lo + dlo)
        let nla = (la + dla).max(-82.0).min(82.0)
        let ngm = @types.wrap_lon_deg(gm + dgm)
        let cand = @types.ProjParams::new(
          proj_id,
          lon_0=nlo,
          lat_0=nla,
          gamma=ngm,
        )
        let ca = audit_sample_points(cand, pts)
        evals = evals + 1
        let obj = objective_for_audit(ca)
        if obj < best_obj - 1.0e-7 {
          best_obj = obj
          best_params = cand
          best_audit = ca
          lo = nlo
          la = nla
          gm = ngm
        }
      }
    }
  }

  let impr = if base_audit.airy_kavrayskiy_rms > 1.0e-9 {
    100.0 *
    (base_audit.airy_kavrayskiy_rms - best_audit.airy_kavrayskiy_rms) /
    base_audit.airy_kavrayskiy_rms
  } else {
    0.0
  }
  {
    proj_id,
    proj_name: pname,
    baseline_params,
    optimal_params: best_params,
    baseline_ak_rms: base_audit.airy_kavrayskiy_rms,
    optimal_ak_rms: best_audit.airy_kavrayskiy_rms,
    improvement_pct: impr.max(0.0),
    baseline_max_angle: base_audit.max_angular_deg,
    optimal_max_angle: best_audit.max_angular_deg,
    baseline_max_area: base_audit.max_area_ratio,
    optimal_max_area: best_audit.max_area_ratio,
    sample_count: best_audit.sample_count,
    evaluations: evals.to_int(),
  }
}
