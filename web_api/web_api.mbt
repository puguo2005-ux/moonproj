///|
/// Foreign-library Web & Wasm-GC API for `moonproj` Cartography Engine:
/// Exposes zero-JSON flat-array hot paths, 29-projection 3-axis cartography,
/// pure-MoonBit spherical/antimeridian/6-lobe clipping & adaptive resampling,
/// Tissot & Airy-Kavrayskiy regional distortion auditing, headless SVG compilation,
/// `wuhaiting321/mooncrs` + `ChrisTu117/moongeodesy` ecosystem bridges, and zero-import Wasm-GC benchmarks.

///|
fn err_json(msg : String) -> String {
  let m : Map[String, Json] = Map([])
  m["ok"] = Json::boolean(false)
  m["error"] = Json::string(msg)
  Json::object(m).stringify()
}

///|
fn ok_json(m : Map[String, Json]) -> String {
  m["ok"] = Json::boolean(true)
  Json::object(m).stringify()
}

///|
fn build_params(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
) -> @types.ProjParams {
  let opt_l1 : Double? = if lat_1.is_nan() { None } else { Some(lat_1) }
  let opt_l2 : Double? = if lat_2.is_nan() { None } else { Some(lat_2) }
  let opt_lts : Double? = if proj_id == "cea" {
    Some(if lat_1.is_nan() { 30.0 } else { lat_1 })
  } else {
    None
  }
  @types.ProjParams::new(
    proj_id,
    lon_0~,
    lat_0~,
    gamma~,
    lat_1?=opt_l1,
    lat_2?=opt_l2,
    lat_ts?=opt_lts,
  )
}

///|
/// Forward-project a single geographic point `(lon_deg, lat_deg)` through any of the 29 projections
/// with optional 3-axis spherical rotation `(lon_0, lat_0, gamma)`, plus inverse roundtrip check.
#export_name("project_point_json")
pub fn project_point_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  lon_deg : Double,
  lat_deg : Double,
) -> String {
  try {
    let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
    let cp = @projections.CartoProjection::from_params(p)
    let out = cp.forward_deg(lon_deg, lat_deg)
    let back = cp.inverse_deg(out.x, out.y)
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(out.x)
    m["y"] = Json::number(out.y)
    m["back_lon"] = Json::number(back.x)
    m["back_lat"] = Json::number(back.y)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Inverse-project `(x, y)` back to true geographic `(lon_deg, lat_deg)` (undoing 3-axis rotation).
#export_name("unproject_point_json")
pub fn unproject_point_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  x : Double,
  y : Double,
) -> String {
  try {
    let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
    let cp = @projections.CartoProjection::from_params(p)
    let geo = cp.inverse_deg(x, y)
    let m : Map[String, Json] = Map([])
    m["lon"] = Json::number(geo.x)
    m["lat"] = Json::number(geo.y)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// High-speed zero-JSON flat batch forward projection `[lon0, lat0, ...]` -> `[x0, y0, ...]`.
/// Out-of-domain coordinates emit `(NaN, NaN)`. Supports all 29 projections and 3-axis `gamma` roll.
#export_name("project_flat_carto")
pub fn project_flat_carto(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  coords : FixedArray[Double],
) -> FixedArray[Double] {
  let n = coords.length()
  let out : FixedArray[Double] = FixedArray::make(n, 0.0 / 0.0)
  let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
  let cp_opt : @projections.CartoProjection? = Some(
    @projections.CartoProjection::from_params(p),
  ) catch {
    _ => None
  }
  match cp_opt {
    None => out
    Some(cp) => {
      let mut i = 0
      while i + 1 < n {
        try {
          let pt = cp.forward_deg(coords[i], coords[i + 1])
          out[i] = pt.x
          out[i + 1] = pt.y
        } catch {
          _ => ()
        }
        i = i + 2
      }
      out
    }
  }
}

///|
/// Zero-JSON pure-MoonBit cartographic polygon clipping, adaptive great-circle resampling & projection!
/// Accepts flat `[lon0, lat0, ...]` for one closed ring and returns flat `[x, y, ..., NaN, NaN, x, y, ...]`
/// where `(NaN, NaN)` delimits clipped sub-polygons (horizon, antimeridian, Antarctica, or Goode 6-lobe).
#export_name("clip_project_ring_flat")
pub fn clip_project_ring_flat(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  ring_flat : FixedArray[Double],
  tolerance_m : Double,
) -> FixedArray[Double] {
  let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
  let ring : Array[@types.Coord2D] = []
  let mut i = 0
  while i + 1 < ring_flat.length() {
    ring.push(@types.Coord2D::new(ring_flat[i], ring_flat[i + 1]))
    i = i + 2
  }
  let res : Array[Array[@types.Coord2D]]? = Some(
    @render.clip_and_project_polygon(
      p,
      ring,
      tolerance_m=if tolerance_m <= 0.0 { 45000.0 } else { tolerance_m },
      max_depth=4,
    ),
  ) catch {
    _ => None
  }
  let out : Array[Double] = []
  let nan = 0.0 / 0.0
  match res {
    Some(pieces) =>
      for k = 0; k < pieces.length(); k = k + 1 {
        if k > 0 {
          out.push(nan)
          out.push(nan)
        }
        let poly = pieces[k]
        for j = 0; j < poly.length(); j = j + 1 {
          out.push(poly[j].x)
          out.push(poly[j].y)
        }
      }
    None => ()
  }
  FixedArray::from_array(out)
}

///|
/// Zero-JSON pure-MoonBit polyline clipping, adaptive resampling & projection (for graticules & routes).
#export_name("clip_project_line_flat")
pub fn clip_project_line_flat(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  line_flat : FixedArray[Double],
  tolerance_m : Double,
) -> FixedArray[Double] {
  let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
  let line : Array[@types.Coord2D] = []
  let mut i = 0
  while i + 1 < line_flat.length() {
    line.push(@types.Coord2D::new(line_flat[i], line_flat[i + 1]))
    i = i + 2
  }
  let res : Array[Array[@types.Coord2D]]? = Some(
    @render.clip_and_project_polyline(
      p,
      line,
      tolerance_m=if tolerance_m <= 0.0 { 60000.0 } else { tolerance_m },
      max_depth=4,
    ),
  ) catch {
    _ => None
  }
  let out : Array[Double] = []
  let nan = 0.0 / 0.0
  match res {
    Some(segs) =>
      for k = 0; k < segs.length(); k = k + 1 {
        if k > 0 {
          out.push(nan)
          out.push(nan)
        }
        let seg = segs[k]
        for j = 0; j < seg.length(); j = j + 1 {
          out.push(seg[j].x)
          out.push(seg[j].y)
        }
      }
    None => ()
  }
  FixedArray::from_array(out)
}

///|
/// Synchronized cubic-eased coordinate morphing between two projected flat arrays.
#export_name("morph_coords_flat")
pub fn morph_coords_flat(
  from_xy : FixedArray[Double],
  to_xy : FixedArray[Double],
  t : Double,
) -> FixedArray[Double] {
  let a = Array::from_iter(from_xy.iter())
  let b = Array::from_iter(to_xy.iter())
  FixedArray::from_array(@render.morph_coords_flat(a, b, t))
}

///|
/// High-speed zero-JSON batch local distortion factors for live 225-country heatmaps:
/// Input `[lon0, lat0, lon1, lat1, ...]` -> Output `[s0, omega_deg0, s1, omega_deg1, ...]`
/// (`NaN, NaN` for out-of-domain points). Replaces 225 JSON parses/frame with 1 flat call!
#export_name("batch_distortion_flat")
pub fn batch_distortion_flat(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  coords : FixedArray[Double],
) -> FixedArray[Double] {
  let n = coords.length()
  let out : FixedArray[Double] = FixedArray::make(n, 0.0 / 0.0)
  let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
  let cp_opt : @projections.CartoProjection? = Some(
    @projections.CartoProjection::from_params(p),
  ) catch {
    _ => None
  }
  match cp_opt {
    None => out
    Some(cp) => {
      let mut i = 0
      while i + 1 < n {
        try {
          let f = @distortion.compute_factors_with(
            cp,
            p,
            coords[i],
            coords[i + 1],
          )
          out[i] = f.areal_scale
          out[i + 1] = f.max_angular_distortion_deg
        } catch {
          _ => ()
        }
        i = i + 2
      }
      out
    }
  }
}

///|
/// Compute local Tissot indicatrix & distortion factors at `(lon_deg, lat_deg)`.
#export_name("distortion_point_json")
pub fn distortion_point_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  lon_deg : Double,
  lat_deg : Double,
) -> String {
  try {
    let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
    let cp = @projections.CartoProjection::from_params(p)
    let pt = cp.forward_deg(lon_deg, lat_deg)
    let f = @distortion.compute_factors_with(cp, p, lon_deg, lat_deg)
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(pt.x)
    m["y"] = Json::number(pt.y)
    m["h"] = Json::number(f.meridional_scale)
    m["k"] = Json::number(f.parallel_scale)
    m["s"] = Json::number(f.areal_scale)
    m["a"] = Json::number(f.tissot_a)
    m["b"] = Json::number(f.tissot_b)
    m["omega_deg"] = Json::number(f.max_angular_distortion_deg)
    m["convergence_deg"] = Json::number(f.meridian_convergence_deg)
    m["ellipse_angle_rad"] = Json::number(f.ellipse_angle_rad)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Generate a global grid of Tissot distortion ellipses in projected coordinates.
#export_name("tissot_grid_json")
pub fn tissot_grid_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  radius_m : Double,
) -> String {
  let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
  let cp_opt : @projections.CartoProjection? = Some(
    @projections.CartoProjection::from_params(p),
  ) catch {
    _ => None
  }
  let lats = [-60.0, -30.0, 0.0, 30.0, 60.0]
  let lons = [-150.0, -100.0, -50.0, 0.0, 50.0, 100.0, 150.0]
  let items : Array[Json] = []
  match cp_opt {
    None => ()
    Some(cp) =>
      for la = 0; la < lats.length(); la = la + 1 {
        for lo = 0; lo < lons.length(); lo = lo + 1 {
          try {
            let f = @distortion.compute_factors_with(cp, p, lons[lo], lats[la])
            let ring = @distortion.sample_tissot_ellipse_with(
              cp,
              p,
              lons[lo],
              lats[la],
              radius_m,
              24,
            )
            let pts : Array[Json] = []
            for i = 0; i < ring.length(); i = i + 1 {
              pts.push(
                Json::array([Json::number(ring[i].x), Json::number(ring[i].y)]),
              )
            }
            let entry : Map[String, Json] = Map([])
            entry["lon"] = Json::number(lons[lo])
            entry["lat"] = Json::number(lats[la])
            entry["s"] = Json::number(f.areal_scale)
            entry["omega_deg"] = Json::number(f.max_angular_distortion_deg)
            entry["ring"] = Json::array(pts)
            items.push(Json::object(entry))
          } catch {
            _ => ()
          }
        }
      }
  }
  let m : Map[String, Json] = Map([])
  m["ellipses"] = Json::array(items)
  ok_json(m)
}

///|
/// Run Airy-Kavrayskiy regional distortion auditing across 21 projections and return
/// a ranked leaderboard JSON array (`priority`: `"balanced"`, `"equal-area"`, `"conformal"`).
#export_name("rank_projections_json")
pub fn rank_projections_json(
  lon_min : Double,
  lat_min : Double,
  lon_max : Double,
  lat_max : Double,
  step_deg : Double,
  priority : String,
) -> String {
  let step = if step_deg < 2.0 { 2.0 } else { step_deg }
  let ranked = @distortion.rank_projections_for_region(
    lon_min,
    lat_min,
    lon_max,
    lat_max,
    step_deg=step,
    priority~,
  )
  let arr : Array[Json] = []
  for i = 0; i < ranked.length(); i = i + 1 {
    let a = ranked[i]
    let opt = @distortion.optimal_params_for_region(
      a.proj_id,
      lon_min,
      lat_min,
      lon_max,
      lat_max,
    )
    let row : Map[String, Json] = Map([])
    row["rank"] = Json::number((i + 1).to_double())
    row["proj_id"] = Json::string(a.proj_id)
    row["proj_name"] = Json::string(a.proj_name)
    row["category"] = Json::string(a.category)
    row["sample_count"] = Json::number(a.sample_count.to_double())
    row["coverage_pct"] = Json::number(a.coverage_pct)
    row["airy_kavrayskiy_rms"] = Json::number(a.airy_kavrayskiy_rms)
    row["rms_area_log2"] = Json::number(a.rms_area_log2)
    row["rms_angular_deg"] = Json::number(a.rms_angular_deg)
    row["max_area_ratio"] = Json::number(a.max_area_ratio)
    row["max_angular_deg"] = Json::number(a.max_angular_deg)
    row["score"] = Json::number(a.score)
    row["opt_lon_0"] = Json::number(opt.lon_0)
    row["opt_lat_0"] = Json::number(opt.lat_0)
    row["opt_lat_1"] = match opt.lat_1 {
      Some(v) => Json::number(v)
      None => Json::null()
    }
    row["opt_lat_2"] = match opt.lat_2 {
      Some(v) => Json::number(v)
      None => Json::null()
    }
    arr.push(Json::object(row))
  }
  let m : Map[String, Json] = Map([])
  m["priority"] = Json::string(priority)
  m["rankings"] = Json::array(arr)
  ok_json(m)
}

///|
/// Auto-Cartographer Polygon-Masked Oblique/Conic Parameter Optimizer exported to JS/Wasm-GC:
/// Takes a study polygon ring `ring_flat = [lon0, lat0, lon1, lat1, ...]`, finds optimal
/// `(lon_0, lat_0, gamma)` (or `(lon_0, lat_1, lat_2)` for conics) minimizing polygon-masked
/// Airy-Kavrayskiy distortion, and returns baseline vs optimal metrics JSON.
#export_name("optimize_projection_json")
pub fn optimize_projection_json(
  proj_id : String,
  ring_flat : FixedArray[Double],
  step_deg : Double,
) -> String {
  let ring : Array[@types.Coord2D] = []
  let mut i = 0
  while i + 1 < ring_flat.length() {
    ring.push(@types.Coord2D::new(ring_flat[i], ring_flat[i + 1]))
    i = i + 2
  }
  if ring.length() < 3 {
    return err_json("study polygon requires at least 3 vertices")
  }
  let step = if step_deg < 0.8 { 0.8 } else { step_deg }
  let res = @distortion.optimize_projection_for_polygon(
    proj_id,
    ring,
    step_deg=step,
  )
  let m : Map[String, Json] = Map([])
  m["proj_id"] = Json::string(res.proj_id)
  m["proj_name"] = Json::string(res.proj_name)
  m["base_lon_0"] = Json::number(res.baseline_params.lon_0)
  m["base_lat_0"] = Json::number(res.baseline_params.lat_0)
  m["base_gamma"] = Json::number(res.baseline_params.gamma)
  m["opt_lon_0"] = Json::number(res.optimal_params.lon_0)
  m["opt_lat_0"] = Json::number(res.optimal_params.lat_0)
  m["opt_gamma"] = Json::number(res.optimal_params.gamma)
  m["opt_lat_1"] = match res.optimal_params.lat_1 {
    Some(v) => Json::number(v)
    None => Json::null()
  }
  m["opt_lat_2"] = match res.optimal_params.lat_2 {
    Some(v) => Json::number(v)
    None => Json::null()
  }
  m["baseline_ak_rms"] = Json::number(res.baseline_ak_rms)
  m["optimal_ak_rms"] = Json::number(res.optimal_ak_rms)
  m["improvement_pct"] = Json::number(res.improvement_pct)
  m["baseline_max_angle"] = Json::number(res.baseline_max_angle)
  m["optimal_max_angle"] = Json::number(res.optimal_max_angle)
  m["baseline_max_area"] = Json::number(res.baseline_max_area)
  m["optimal_max_area"] = Json::number(res.optimal_max_area)
  m["sample_count"] = Json::number(res.sample_count.to_double())
  m["evaluations"] = Json::number(res.evaluations.to_double())
  ok_json(m)
}

///|
/// Headless Pure-MoonBit SVG Vector Map Compiler exported to JS/Wasm:
/// Accepts a JSON array of features `[{"id":"CHN","name":"China","rings":[[[lon,lat],...]]}]`
/// and returns a standalone publication-grade `<svg>` string compiled 100% inside MoonBit.
#export_name("compile_svg_map_json")
pub fn compile_svg_map_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  theme_name : String,
  title : String,
  show_graticule : Bool,
  show_tissot : Bool,
  highlight_id : String,
  features_json : String,
) -> String {
  try {
    let parsed = @json.parse(features_json) catch {
      e => return err_json("invalid features_json: " + e.to_string())
    }
    let feats : Array[@types.CartoFeature] = []
    match parsed {
      Json::Array(items) =>
        for i = 0; i < items.length(); i = i + 1 {
          match items[i] {
            Json::Object(obj) => {
              let fid = match obj.get("id") {
                Some(Json::String(s)) => s
                _ => "F" + i.to_string()
              }
              let fname = match obj.get("name") {
                Some(Json::String(s)) => s
                _ => fid
              }
              let rings : Array[Array[@types.Coord2D]] = []
              match obj.get("rings") {
                Some(Json::Array(r_arr)) =>
                  for r = 0; r < r_arr.length(); r = r + 1 {
                    match r_arr[r] {
                      Json::Array(pts_arr) => {
                        let ring : Array[@types.Coord2D] = []
                        for k = 0; k < pts_arr.length(); k = k + 1 {
                          match pts_arr[k] {
                            Json::Array(pair) if pair.length() >= 2 =>
                              match (pair[0], pair[1]) {
                                (Json::Number(lo, ..), Json::Number(la, ..)) =>
                                  ring.push(@types.Coord2D::new(lo, la))
                                _ => ()
                              }
                            _ => ()
                          }
                        }
                        if ring.length() >= 3 {
                          rings.push(ring)
                        }
                      }
                      _ => ()
                    }
                  }
                _ => ()
              }
              if rings.length() > 0 {
                feats.push(@types.CartoFeature::new(fid, fname, rings))
              }
            }
            _ => ()
          }
        }
      _ => return err_json("features_json must be a JSON array")
    }
    let theme = match theme_name {
      "atlas" => @render.SvgTheme::ClassicAtlas
      "blueprint" => @render.SvgTheme::Blueprint
      _ => @render.SvgTheme::DarkOcean
    }
    let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
    let cfg = @render.SvgMapConfig::default(
      width=1200.0,
      height=640.0,
      theme~,
      title~,
      show_graticule~,
      show_tissot~,
      highlight_id~,
      resample_tolerance_m=55000.0,
    )
    let svg = @render.render_svg_map(p, feats, config=cfg)
    let m : Map[String, Json] = Map([])
    m["svg"] = Json::string(svg)
    m["bytes"] = Json::number(svg.length().to_double())
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Pure-MoonBit Choropleth Classifier exported to JS/Wasm-GC:
/// Takes a flat `FixedArray[Double]` of numeric values (`NaN` = missing), runs exact
/// Fisher-Jenks DP / Quantile / Equal-Interval classification and ColorBrewer/Viridis ramp
/// assignment inside MoonBit, and returns bounds, GVF, colors, counts, and per-item class indices.
#export_name("classify_choropleth_json")
pub fn classify_choropleth_json(
  values_flat : FixedArray[Double],
  num_classes : Int32,
  method_name : String,
  ramp_name : String,
) -> String {
  let arr = Array::from_iter(values_flat.iter())
  let scheme = @render.parse_class_method(method_name)
  let ramp = @render.parse_color_ramp(ramp_name)
  let cb = @render.classify_values(arr, num_classes~, scheme~, ramp~)
  let bounds_j : Array[Json] = []
  for i = 0; i < cb.bounds.length(); i = i + 1 {
    bounds_j.push(Json::number(cb.bounds[i]))
  }
  let colors_j : Array[Json] = []
  for i = 0; i < cb.colors.length(); i = i + 1 {
    colors_j.push(Json::string(cb.colors[i]))
  }
  let counts_j : Array[Json] = []
  for i = 0; i < cb.counts.length(); i = i + 1 {
    counts_j.push(Json::number(cb.counts[i].to_double()))
  }
  let indices_j : Array[Json] = []
  for i = 0; i < arr.length(); i = i + 1 {
    match cb.class_index(arr[i]) {
      Some(idx) => indices_j.push(Json::number(idx.to_double()))
      None => indices_j.push(Json::number(-1.0))
    }
  }
  let m : Map[String, Json] = Map([])
  m["method"] = Json::string(@render.class_method_label(cb.scheme))
  m["ramp"] = Json::string(ramp_name)
  m["num_classes"] = Json::number(cb.num_classes.to_double())
  m["min"] = Json::number(cb.min_val)
  m["max"] = Json::number(cb.max_val)
  m["gvf"] = Json::number(cb.gvf)
  m["bounds"] = Json::array(bounds_j)
  m["colors"] = Json::array(colors_j)
  m["counts"] = Json::array(counts_j)
  m["class_indices"] = Json::array(indices_j)
  ok_json(m)
}

///|
/// Publication-Grade Pure-MoonBit Choropleth SVG Map Compiler:
/// Compiles features + optional thematic value map (`{"CHN": 9411108, ...}`) with Fisher-Jenks
/// / Quantile / Equal classification, stepped legend, dynamic ground scale bar, true-north
/// meridian convergence compass (`gamma`), and graticule neatline ticks — zero DOM required.
#export_name("compile_choropleth_svg_json")
pub fn compile_choropleth_svg_json(
  proj_id : String,
  lon_0 : Double,
  lat_0 : Double,
  gamma : Double,
  lat_1 : Double,
  lat_2 : Double,
  theme_name : String,
  title : String,
  show_graticule : Bool,
  show_tissot : Bool,
  show_scale_bar : Bool,
  show_compass : Bool,
  show_neatline : Bool,
  compass_lon : Double,
  compass_lat : Double,
  highlight_id : String,
  method_name : String,
  ramp_name : String,
  num_classes : Int32,
  legend_title : String,
  unit : String,
  features_json : String,
  values_json : String,
) -> String {
  try {
    let parsed = @json.parse(features_json) catch {
      e => return err_json("invalid features_json: " + e.to_string())
    }
    let feats : Array[@types.CartoFeature] = []
    match parsed {
      Json::Array(items) =>
        for i = 0; i < items.length(); i = i + 1 {
          match items[i] {
            Json::Object(obj) => {
              let fid = match obj.get("id") {
                Some(Json::String(s)) => s
                _ => "F" + i.to_string()
              }
              let fname = match obj.get("name") {
                Some(Json::String(s)) => s
                _ => fid
              }
              let rings : Array[Array[@types.Coord2D]] = []
              match obj.get("rings") {
                Some(Json::Array(r_arr)) =>
                  for r = 0; r < r_arr.length(); r = r + 1 {
                    match r_arr[r] {
                      Json::Array(pts_arr) => {
                        let ring : Array[@types.Coord2D] = []
                        for k = 0; k < pts_arr.length(); k = k + 1 {
                          match pts_arr[k] {
                            Json::Array(pair) if pair.length() >= 2 =>
                              match (pair[0], pair[1]) {
                                (Json::Number(lo, ..), Json::Number(la, ..)) =>
                                  ring.push(@types.Coord2D::new(lo, la))
                                _ => ()
                              }
                            _ => ()
                          }
                        }
                        if ring.length() >= 3 {
                          rings.push(ring)
                        }
                      }
                      _ => ()
                    }
                  }
                _ => ()
              }
              if rings.length() > 0 {
                feats.push(@types.CartoFeature::new(fid, fname, rings))
              }
            }
            _ => ()
          }
        }
      _ => return err_json("features_json must be a JSON array")
    }
    let val_map : Map[String, Double] = Map([])
    if values_json.length() > 2 {
      let vparsed = @json.parse(values_json) catch {
        e => return err_json("invalid values_json: " + e.to_string())
      }
      match vparsed {
        Json::Object(vobj) =>
          vobj.each(fn(k, v) {
            match v {
              Json::Number(num, ..) => val_map[k] = num
              _ => ()
            }
          })
        _ => ()
      }
    }
    let theme = match theme_name {
      "atlas" => @render.SvgTheme::ClassicAtlas
      "blueprint" => @render.SvgTheme::Blueprint
      _ => @render.SvgTheme::DarkOcean
    }
    let p = build_params(proj_id, lon_0, lat_0, gamma, lat_1, lat_2)
    let base_cfg = @render.SvgMapConfig::default(
      width=1200.0,
      height=680.0,
      theme~,
      title~,
      show_graticule~,
      show_tissot~,
      show_scale_bar~,
      show_compass~,
      show_neatline~,
      compass_lon~,
      compass_lat~,
      highlight_id~,
      resample_tolerance_m=55000.0,
    )
    let m : Map[String, Json] = Map([])
    if val_map.length() > 0 {
      let spec = @render.ChoroplethSpec::new(
        val_map,
        num_classes~,
        scheme=@render.parse_class_method(method_name),
        ramp=@render.parse_color_ramp(ramp_name),
        legend_title~,
        unit~,
      )
      let (svg, cb) = @render.render_choropleth_svg(
        p,
        feats,
        spec,
        config=base_cfg,
      )
      m["svg"] = Json::string(svg)
      m["bytes"] = Json::number(svg.length().to_double())
      m["gvf"] = Json::number(cb.gvf)
      m["num_classes"] = Json::number(cb.num_classes.to_double())
    } else {
      let svg = @render.render_svg_map(p, feats, config=base_cfg)
      m["svg"] = Json::string(svg)
      m["bytes"] = Json::number(svg.length().to_double())
    }
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Ecosystem Interop 1 (`wuhaiting321/mooncrs`):
/// Transform engineering CRS (`EPSG:xxxx`, WKT2, PROJ) with official accuracy & area-of-use report.
#export_name("mooncrs_transform_json")
pub fn mooncrs_transform_json(
  src_crs : String,
  dst_crs : String,
  x : Double,
  y : Double,
) -> String {
  try {
    let r = @interop.mooncrs_transform_with_report(src_crs, dst_crs, x, y)
    let warns : Array[Json] = []
    for i = 0; i < r.warnings.length(); i = i + 1 {
      warns.push(Json::string(r.warnings[i]))
    }
    let m : Map[String, Json] = Map([])
    m["x"] = Json::number(r.x)
    m["y"] = Json::number(r.y)
    m["operation_code"] = Json::string(r.operation_code)
    m["operation_name"] = Json::string(r.operation_name)
    m["accuracy_text"] = Json::string(r.accuracy_text)
    m["is_clean"] = Json::boolean(r.is_clean)
    m["warnings"] = Json::array(warns)
    m["report_text"] = Json::string(r.report_text)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Ecosystem Interop 2 (`ChrisTu117/moongeodesy/geodesic`):
/// WGS84 Karney geodesic vs rhumb-line route analysis & densified waypoints.
#export_name("geodesic_route_json")
pub fn geodesic_route_json(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
  steps : Int32,
) -> String {
  let r = @interop.geodesic_route_analysis(lon1, lat1, lon2, lat2, steps~)
  let g_arr : Array[Json] = []
  for i = 0; i < r.geodesic_points.length(); i = i + 1 {
    g_arr.push(
      Json::array([
        Json::number(r.geodesic_points[i].x),
        Json::number(r.geodesic_points[i].y),
      ]),
    )
  }
  let r_arr : Array[Json] = []
  for i = 0; i < r.rhumb_points.length(); i = i + 1 {
    r_arr.push(
      Json::array([
        Json::number(r.rhumb_points[i].x),
        Json::number(r.rhumb_points[i].y),
      ]),
    )
  }
  let m : Map[String, Json] = Map([])
  m["geodesic_km"] = Json::number(r.geodesic_km)
  m["rhumb_km"] = Json::number(r.rhumb_km)
  m["saved_km"] = Json::number(r.saved_km)
  m["saved_pct"] = Json::number(r.saved_pct)
  m["initial_azimuth_deg"] = Json::number(r.initial_azimuth_deg)
  m["final_azimuth_deg"] = Json::number(r.final_azimuth_deg)
  m["rhumb_azimuth_deg"] = Json::number(r.rhumb_azimuth_deg)
  m["geodesic_points"] = Json::array(g_arr)
  m["rhumb_points"] = Json::array(r_arr)
  ok_json(m)
}

///|
/// Ecosystem Interop 3 (`ChrisTu117/moongeodesy/geodesic`):
/// Zero-JSON WGS84 ellipsoidal geodesic range circle (`[lon0, lat0, ...]`).
#export_name("geodesic_circle_flat")
pub fn geodesic_circle_flat(
  lon_deg : Double,
  lat_deg : Double,
  radius_km : Double,
  steps : Int32,
) -> FixedArray[Double] {
  let pts = @interop.geodesic_circle(lon_deg, lat_deg, radius_km, steps~)
  let out : FixedArray[Double] = FixedArray::make(pts.length() * 2, 0.0)
  for i = 0; i < pts.length(); i = i + 1 {
    out[i * 2] = pts[i].x
    out[i * 2 + 1] = pts[i].y
  }
  out
}

///|
/// Ecosystem Interop 4 (`ChrisTu117/moongeodesy/geodesic`):
/// Zero-JSON WGS84 ellipsoidal polygon area (`[area_km2, perimeter_km]`).
#export_name("polygon_area_flat")
pub fn polygon_area_flat(ring_flat : FixedArray[Double]) -> FixedArray[Double] {
  let ring : Array[@types.Coord2D] = []
  let mut i = 0
  while i + 1 < ring_flat.length() {
    ring.push(@types.Coord2D::new(ring_flat[i], ring_flat[i + 1]))
    i = i + 2
  }
  let res = @interop.geodesic_polygon_area(ring)
  [res.area_km2, res.perimeter_km]
}

///|
/// Ecosystem Interop 5 (`ChrisTu117/moongeodesy/cn`):
/// China coordinate conversion (`wgs84_to_gcj02`, `gcj02_to_wgs84`, `wgs84_to_bd09`, etc.).
#export_name("china_convert_json")
pub fn china_convert_json(
  mode : String,
  lon_deg : Double,
  lat_deg : Double,
) -> String {
  try {
    let pt = @interop.china_convert(mode, lon_deg, lat_deg)
    let m : Map[String, Json] = Map([])
    m["lon"] = Json::number(pt.x)
    m["lat"] = Json::number(pt.y)
    ok_json(m)
  } catch {
    err => err_json("\{err}")
  }
}

///|
/// Zero-import Wasm-GC vs JS ESM head-to-head cartographic benchmark kernel.
/// Returns a deterministic floating-point checksum to prevent dead-code elimination.
///   case_id 0: Thematic Projections (Winkel Tripel + Natural Earth forward)
///   case_id 1: 3-Axis Spherical Rotation + Horizon Small-Circle Clipping
///   case_id 2: 6-Lobe Interrupted Goode Homolosine Forward + Inverse
///   case_id 3: Tissot Indicatrix & Airy-Kavrayskiy Distortion Jacobian
///   case_id 4: Karney Ellipsoidal Geodesic Inverse (via `ChrisTu117/moongeodesy`)
#export_name("benchmark_case")
pub fn benchmark_case(case_id : Int32, count : Int32) -> Double {
  let n = if count < 1 { 1 } else { count }
  let mut acc = 0.0
  match case_id {
    0 => {
      let wt = @projections.WinkelTripelProj::from_params(
        @types.ProjParams::new("wintri", lon_0=105.0),
      )
      let ne = @projections.NaturalEarthProj::from_params(
        @types.ProjParams::new("natearth", lon_0=105.0),
      )
      for i = 0; i < n; i = i + 1 {
        let f = i.to_double()
        let lon = @types.deg_to_rad(-170.0 + f * 37.0 % 340.0)
        let lat = @types.deg_to_rad(-75.0 + f * 19.0 % 150.0)
        let p1 = wt.forward(lon, lat)
        let p2 = ne.forward(lon, lat)
        acc = acc + (p1.x + p2.y) * 1.0e-7
      }
      acc
    }
    1 => {
      let rot = @rotation.Rotation3D::from_center(
        105.0,
        center_lat=35.0,
        roll_gamma=22.5,
      )
      let quad = [
        @types.Coord2D::new(75.0, 15.0),
        @types.Coord2D::new(145.0, 15.0),
        @types.Coord2D::new(145.0, 60.0),
        @types.Coord2D::new(75.0, 60.0),
        @types.Coord2D::new(75.0, 15.0),
      ]
      let iters = (n / 10).max(1)
      for i = 0; i < iters; i = i + 1 {
        let f = i.to_double()
        let v = rot.forward(100.0 + f % 40.0, 20.0 + f % 30.0)
        let clipped = @clip.clip_polygon_circle(quad, rot, 89.5)
        acc = acc + v.x + clipped.length().to_double()
      }
      acc
    }
    2 => {
      let goode = @projections.GoodeHomolosineProj::from_params(
        @types.ProjParams::new("goode"),
      )
      for i = 0; i < n; i = i + 1 {
        let f = i.to_double()
        let lon = @types.deg_to_rad(-170.0 + f * 29.0 % 340.0)
        let lat = @types.deg_to_rad(-70.0 + f * 17.0 % 140.0)
        let p = goode.forward(lon, lat)
        try {
          let b = goode.inverse(p.x, p.y)
          acc = acc + b.x + b.y
        } catch {
          _ => ()
        }
      }
      acc
    }
    3 => {
      let p = @types.ProjParams::new(
        "eqearth",
        lon_0=105.0,
        lat_0=15.0,
        gamma=12.0,
      )
      let cp_opt : @projections.CartoProjection? = Some(
        @projections.CartoProjection::from_params(p),
      ) catch {
        _ => None
      }
      let iters = (n / 4).max(1)
      match cp_opt {
        None => ()
        Some(cp) =>
          for i = 0; i < iters; i = i + 1 {
            let f = i.to_double()
            let lon = -160.0 + f * 23.0 % 320.0
            let lat = -70.0 + f * 13.0 % 140.0
            try {
              let df = @distortion.compute_factors_with(cp, p, lon, lat)
              acc = acc + df.areal_scale + df.max_angular_distortion_deg
            } catch {
              _ => ()
            }
          }
      }
      acc
    }
    _ => {
      let iters = (n / 4).max(1)
      for i = 0; i < iters; i = i + 1 {
        let f = i.to_double()
        let lon2 = -120.0 + f * 11.0 % 220.0
        let lat2 = -40.0 + f * 7.0 % 90.0
        let r = @interop.geodesic_route_analysis(
          116.4,
          39.9,
          lon2,
          lat2,
          steps=8,
        )
        acc = acc + r.geodesic_km * 1.0e-4
      }
      acc
    }
  }
}
