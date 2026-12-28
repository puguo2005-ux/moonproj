///|
/// Headless Pure MoonBit SVG Vector Map Compiler:
/// Compiles geographic features, ocean/lobe backdrops, parametric graticules,
/// optional Tissot distortion ellipses, and cartographic metadata directly into
/// standalone publication-ready `<svg>` documents on Native, JS, and Wasm-GC — zero DOM required!

///|
#derive(Debug, Eq)
pub(all) enum SvgTheme {
  DarkOcean
  ClassicAtlas
  Blueprint
}

///|
#derive(Debug, Eq)
pub(all) struct SvgMapConfig {
  width : Double
  height : Double
  padding : Double
  theme : SvgTheme
  title : String
  subtitle : String
  show_graticule : Bool
  show_tissot : Bool
  show_outline : Bool
  show_legend : Bool
  show_scale_bar : Bool
  show_compass : Bool
  show_neatline : Bool
  compass_lon : Double?
  compass_lat : Double?
  choropleth : ClassBreaks?
  choropleth_title : String
  choropleth_unit : String
  highlight_id : String
  resample_tolerance_m : Double
}

///|
pub fn SvgMapConfig::default(
  width~ : Double = 1000.0,
  height~ : Double = 540.0,
  padding~ : Double = 36.0,
  theme~ : SvgTheme = SvgTheme::DarkOcean,
  title~ : String = "moonproj Cartographic Map",
  subtitle~ : String = "",
  show_graticule~ : Bool = true,
  show_tissot~ : Bool = false,
  show_outline~ : Bool = true,
  show_legend~ : Bool = true,
  show_scale_bar~ : Bool = true,
  show_compass~ : Bool = true,
  show_neatline~ : Bool = true,
  compass_lon? : Double,
  compass_lat? : Double,
  choropleth? : ClassBreaks,
  choropleth_title~ : String = "",
  choropleth_unit~ : String = "",
  highlight_id~ : String = "",
  resample_tolerance_m~ : Double = 40000.0,
) -> SvgMapConfig {
  {
    width,
    height,
    padding,
    theme,
    title,
    subtitle,
    show_graticule,
    show_tissot,
    show_outline,
    show_legend,
    show_scale_bar,
    show_compass,
    show_neatline,
    compass_lon,
    compass_lat,
    choropleth,
    choropleth_title,
    choropleth_unit,
    highlight_id,
    resample_tolerance_m,
  }
}

///|
priv struct Palette {
  bg : String
  ocean : String
  ocean_stroke : String
  grat : String
  equator : String
  land_fill : String
  land_stroke : String
  highlight_fill : String
  highlight_stroke : String
  text_main : String
  text_muted : String
}

///|
fn theme_palette(theme : SvgTheme) -> Palette {
  match theme {
    SvgTheme::DarkOcean =>
      {
        bg: "#070b14",
        ocean: "#0d1a33",
        ocean_stroke: "#38bdf8",
        grat: "rgba(148,163,184,0.22)",
        equator: "rgba(56,189,248,0.48)",
        land_fill: "#1e3a5f",
        land_stroke: "#60a5fa",
        highlight_fill: "#0284c7",
        highlight_stroke: "#7dd3fc",
        text_main: "#f1f5f9",
        text_muted: "#94a3b8",
      }
    SvgTheme::ClassicAtlas =>
      {
        bg: "#f8fafc",
        ocean: "#dbeafe",
        ocean_stroke: "#2563eb",
        grat: "rgba(30,64,175,0.18)",
        equator: "rgba(37,99,235,0.45)",
        land_fill: "#d1fae5",
        land_stroke: "#047857",
        highlight_fill: "#f59e0b",
        highlight_stroke: "#b45309",
        text_main: "#0f172a",
        text_muted: "#475569",
      }
    SvgTheme::Blueprint =>
      {
        bg: "#0a192f",
        ocean: "#112240",
        ocean_stroke: "#64ffda",
        grat: "rgba(100,255,218,0.18)",
        equator: "rgba(100,255,218,0.45)",
        land_fill: "rgba(100,255,218,0.16)",
        land_stroke: "#64ffda",
        highlight_fill: "rgba(56,189,248,0.45)",
        highlight_stroke: "#bae6fd",
        text_main: "#e6f1ff",
        text_muted: "#8892b0",
      }
  }
}

///|
fn fmt1(v : Double) -> String {
  let r = (v * 10.0).round() / 10.0
  let clean = if r == 0.0 { 0.0 } else { r }
  clean.to_string()
}

///|
fn fmt_compact_num(v : Double) -> String {
  let av = v.abs()
  if av >= 1.0e9 {
    let r = (v / 1.0e8).round() / 10.0
    r.to_string() + "B"
  } else if av >= 1.0e6 {
    let r = (v / 1.0e5).round() / 10.0
    r.to_string() + "M"
  } else if av >= 1.0e4 {
    let r = (v / 1.0e2).round() / 10.0
    r.to_string() + "K"
  } else if av >= 100.0 {
    v.round().to_int().to_string()
  } else if av >= 10.0 {
    fmt1(v)
  } else {
    let r = (v * 100.0).round() / 100.0
    r.to_string()
  }
}

///|
fn fmt_lon_label(lon : Double) -> String {
  let w = @types.wrap_lon_deg(lon)
  let r = w.round().to_int()
  if r == 0 {
    "0°"
  } else if r == 180 || r == -180 {
    "180°"
  } else if r > 0 {
    r.to_string() + "°E"
  } else {
    (-r).to_string() + "°W"
  }
}

///|
fn fmt_lat_label(lat : Double) -> String {
  let r = lat.round().to_int()
  if r == 0 {
    "0°"
  } else if r > 0 {
    r.to_string() + "°N"
  } else {
    (-r).to_string() + "°S"
  }
}

///|
fn snap_nice_km(raw_km : Double) -> Double {
  let steps = [
    1.0, 2.0, 5.0, 10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0,
    2500.0, 5000.0, 10000.0,
  ]
  let mut best = steps[0]
  let mut best_diff = (raw_km - steps[0]).abs()
  for i = 1; i < steps.length(); i = i + 1 {
    let d = (raw_km - steps[i]).abs()
    if d < best_diff {
      best_diff = d
      best = steps[i]
    }
  }
  best
}

///|
fn xml_escape(s : String) -> String {
  let sb = StringBuilder()
  let chars = s.to_array()
  for i = 0; i < chars.length(); i = i + 1 {
    match chars[i] {
      '&' => sb.write_string("&amp;")
      '<' => sb.write_string("&lt;")
      '>' => sb.write_string("&gt;")
      '"' => sb.write_string("&quot;")
      c => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
fn build_path_d(
  pts : Array[@types.Coord2D],
  scale : Double,
  cx : Double,
  cy : Double,
  mid_x : Double,
  mid_y : Double,
  close : Bool,
) -> String {
  if pts.length() < 2 {
    return ""
  }
  let sb = StringBuilder()
  let mut started = false
  let mut emitted = 0
  for i = 0; i < pts.length(); i = i + 1 {
    let x = pts[i].x
    let y = pts[i].y
    if x.is_nan() || y.is_nan() || x.is_inf() || y.is_inf() {
      started = false
      continue
    }
    let sx = cx + (x - mid_x) * scale
    let sy = cy - (y - mid_y) * scale
    if !started {
      sb.write_string("M")
      started = true
    } else {
      sb.write_string("L")
    }
    sb.write_string(fmt1(sx))
    sb.write_string(",")
    sb.write_string(fmt1(sy))
    emitted = emitted + 1
  }
  if emitted < 2 {
    return ""
  }
  if close {
    sb.write_string("Z")
  }
  sb.to_string()
}

///|
fn extend_bbox(pts : Array[@types.Coord2D], bounds : Array[Double]) -> Unit {
  for i = 0; i < pts.length(); i = i + 1 {
    let x = pts[i].x
    let y = pts[i].y
    if x.is_nan() || y.is_nan() || x.is_inf() || y.is_inf() {
      continue
    }
    if x < bounds[0] {
      bounds[0] = x
    }
    if y < bounds[1] {
      bounds[1] = y
    }
    if x > bounds[2] {
      bounds[2] = x
    }
    if y > bounds[3] {
      bounds[3] = y
    }
  }
}

///|
/// Generate projected ocean / sphere / 6-lobe outline polygons in canonical projection units.
fn generate_outline_polygons(
  params : @types.ProjParams,
) -> Array[Array[@types.Coord2D]] raise @types.ProjError {
  let (_, base_proj) = split_rotation_and_base(params)
  let out : Array[Array[@types.Coord2D]] = []
  if params.proj == "spilhaus" {
    let half_s = params.datum.ellipsoid.a *
      1.8540746773013719 *
      2.0.sqrt() /
      params.to_meter
    out.push([
      @types.Coord2D::new(-half_s, -half_s),
      @types.Coord2D::new(half_s, -half_s),
      @types.Coord2D::new(half_s, half_s),
      @types.Coord2D::new(-half_s, half_s),
      @types.Coord2D::new(-half_s, -half_s),
    ])
    return out
  }
  if params.proj == "goode" {
    let lobes = @resample.generate_goode_lobe_outlines()
    for i = 0; i < lobes.length(); i = i + 1 {
      let projected : Array[@types.Coord2D] = []
      for j = 0; j < lobes[i].length(); j = j + 1 {
        match project_rotated_deg(base_proj, lobes[i][j].x, lobes[i][j].y) {
          Some(p) => projected.push(p)
          None => ()
        }
      }
      if projected.length() >= 3 {
        out.push(projected)
      }
    }
    return out
  }
  match clip_angle_for_proj(params.proj) {
    Some(angle_deg) => {
      // Circle of angular radius `angle_deg` around rotated origin `(0,0)`
      let rad = @types.deg_to_rad(angle_deg)
      let cos_a = @math.cos(rad)
      let sin_a = @math.sin(rad)
      let ring : Array[@types.Coord2D] = []
      let steps = 120
      for i = 0; i <= steps; i = i + 1 {
        let th = @types.TWO_PI * i.to_double() / steps.to_double()
        let v = @types.Vec3::new(
          cos_a,
          sin_a * @math.cos(th),
          sin_a * @math.sin(th),
        )
        let geo = @types.vec3_to_lonlat(v)
        match project_rotated_deg(base_proj, geo.x, geo.y) {
          Some(p) => ring.push(p)
          None => ()
        }
      }
      if ring.length() >= 3 {
        out.push(ring)
      }
      out
    }
    None => {
      let (min_lat, max_lat, limit_dlon) = strip_bounds_for_proj(params.proj)
      let ring : Array[@types.Coord2D] = []
      let mut lat = min_lat
      while lat <= max_lat + 1.0e-6 {
        ring.push(@types.Coord2D::new(-limit_dlon, lat.min(max_lat)))
        lat = lat + 3.0
      }
      let mut lon = -limit_dlon
      while lon <= limit_dlon + 1.0e-6 {
        ring.push(@types.Coord2D::new(lon.min(limit_dlon), max_lat))
        lon = lon + 8.0
      }
      lat = max_lat
      while lat >= min_lat - 1.0e-6 {
        ring.push(@types.Coord2D::new(limit_dlon, lat.max(min_lat)))
        lat = lat - 3.0
      }
      lon = limit_dlon
      while lon >= -limit_dlon - 1.0e-6 {
        ring.push(@types.Coord2D::new(lon.max(-limit_dlon), min_lat))
        lon = lon - 8.0
      }
      let projected : Array[@types.Coord2D] = []
      for i = 0; i < ring.length(); i = i + 1 {
        match project_rotated_deg(base_proj, ring[i].x, ring[i].y) {
          Some(p) => projected.push(p)
          None => ()
        }
      }
      if projected.length() >= 3 {
        out.push(projected)
      }
      out
    }
  }
}

///|
/// Compile a complete, standalone SVG vector map document in pure MoonBit.
pub fn render_svg_map(
  params : @types.ProjParams,
  features : Array[@types.CartoFeature],
  config~ : SvgMapConfig = SvgMapConfig::default(),
) -> String raise @types.ProjError {
  let pal = theme_palette(config.theme)
  let bounds : Array[Double] = [1.0e30, 1.0e30, -1.0e30, -1.0e30]

  // 1. Project ocean/lobe outlines
  let outlines = if config.show_outline {
    generate_outline_polygons(params)
  } else {
    []
  }
  for i = 0; i < outlines.length(); i = i + 1 {
    extend_bbox(outlines[i], bounds)
  }

  // 2. Project all features via full clipping + adaptive resampling pipeline
  let feat_paths : Array[
    (String, String, String?, Array[Array[@types.Coord2D]]),
  ] = []
  for f = 0; f < features.length(); f = f + 1 {
    let feat = features[f]
    let rings_proj : Array[Array[@types.Coord2D]] = []
    for r = 0; r < feat.rings.length(); r = r + 1 {
      let pieces = clip_and_project_polygon(
        params,
        feat.rings[r],
        tolerance_m=config.resample_tolerance_m,
      )
      for p = 0; p < pieces.length(); p = p + 1 {
        extend_bbox(pieces[p], bounds)
        rings_proj.push(pieces[p])
      }
    }
    feat_paths.push((feat.id, feat.name, feat.fill_override, rings_proj))
  }

  // 3. Project parametric graticule
  let grat_regular : Array[Array[@types.Coord2D]] = []
  let grat_equator : Array[Array[@types.Coord2D]] = []
  if config.show_graticule {
    let g = @resample.generate_graticule(
      step_lon=30.0,
      step_lat=30.0,
      sample_deg=5.0,
    )
    for i = 0; i < g.regular.length(); i = i + 1 {
      let segs = clip_and_project_polyline(
        params,
        g.regular[i],
        tolerance_m=config.resample_tolerance_m * 1.5,
      )
      for s = 0; s < segs.length(); s = s + 1 {
        grat_regular.push(segs[s])
      }
    }
    for i = 0; i < g.equator.length(); i = i + 1 {
      let segs = clip_and_project_polyline(
        params,
        g.equator[i],
        tolerance_m=config.resample_tolerance_m * 1.5,
      )
      for s = 0; s < segs.length(); s = s + 1 {
        grat_equator.push(segs[s])
      }
    }
  }

  // Fallback bounding box if scene is empty
  if bounds[0] >= bounds[2] || bounds[1] >= bounds[3] {
    bounds[0] = -2.0e7
    bounds[1] = -1.0e7
    bounds[2] = 2.0e7
    bounds[3] = 1.0e7
  }
  let bw = (bounds[2] - bounds[0]).max(1.0)
  let bh = (bounds[3] - bounds[1]).max(1.0)
  let has_choropleth = match config.choropleth {
    Some(_) => true
    None => false
  }
  let top_margin = if config.title.length() > 0 { 54.0 } else { config.padding }
  let bot_margin = if has_choropleth {
    78.0
  } else if config.show_legend || config.show_scale_bar {
    50.0
  } else {
    config.padding
  }
  let side_pad = if config.show_neatline {
    config.padding.max(44.0)
  } else {
    config.padding
  }
  let avail_w = (config.width - 2.0 * side_pad).max(100.0)
  let avail_h = (config.height - top_margin - bot_margin).max(100.0)
  let scale = (avail_w / bw).min(avail_h / bh)
  let mid_x = 0.5 * (bounds[0] + bounds[2])
  let mid_y = 0.5 * (bounds[1] + bounds[3])
  let cx = 0.5 * config.width
  let cy = top_margin + 0.5 * avail_h
  let frame_x = side_pad - 10.0
  let frame_y = top_margin - 8.0
  let frame_w = config.width - 2.0 * frame_x
  let frame_h = avail_h + 16.0

  // Pre-build CartoProjection once for Tissot ellipses, neatline ticks, scale bar & compass
  let shared_cp : @projections.CartoProjection? = Some(
    @projections.CartoProjection::from_params(params),
  ) catch {
    _ => None
  }

  // 4. Emit standalone XML/SVG
  let sb = StringBuilder()
  sb.write_string("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 ")
  sb.write_string(fmt1(config.width))
  sb.write_string(" ")
  sb.write_string(fmt1(config.height))
  sb.write_string("\" width=\"")
  sb.write_string(fmt1(config.width))
  sb.write_string("\" height=\"")
  sb.write_string(fmt1(config.height))
  sb.write_string("\">\n")
  if config.title.length() > 0 {
    sb.write_string("  <title>")
    sb.write_string(xml_escape(config.title))
    sb.write_string("</title>\n")
  }
  sb.write_string(
    "  <desc>Compiled headlessly by moonproj Pure MoonBit Cartography Engine (proj=",
  )
  sb.write_string(xml_escape(params.proj))
  sb.write_string(")</desc>\n")
  if config.show_neatline {
    sb.write_string("  <defs><clipPath id=\"neatline-clip\"><rect x=\"")
    sb.write_string(fmt1(frame_x))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(frame_y))
    sb.write_string("\" width=\"")
    sb.write_string(fmt1(frame_w))
    sb.write_string("\" height=\"")
    sb.write_string(fmt1(frame_h))
    sb.write_string("\"/></clipPath></defs>\n")
  }

  // Background
  sb.write_string("  <rect width=\"100%\" height=\"100%\" fill=\"")
  sb.write_string(pal.bg)
  sb.write_string("\"/>\n")

  if config.show_neatline {
    sb.write_string("  <g clip-path=\"url(#neatline-clip)\">\n")
  }

  // Ocean / Lobe Outlines
  if outlines.length() > 0 {
    sb.write_string("  <g id=\"ocean\" fill=\"")
    sb.write_string(pal.ocean)
    sb.write_string("\" stroke=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\" stroke-width=\"1.25\" stroke-opacity=\"0.65\">\n")
    for i = 0; i < outlines.length(); i = i + 1 {
      let d = build_path_d(outlines[i], scale, cx, cy, mid_x, mid_y, true)
      if d.length() > 0 {
        sb.write_string("    <path d=\"")
        sb.write_string(d)
        sb.write_string("\"/>\n")
      }
    }
    sb.write_string("  </g>\n")
  }

  // Graticule
  if grat_regular.length() > 0 || grat_equator.length() > 0 {
    sb.write_string("  <g id=\"graticule\" fill=\"none\" stroke=\"")
    sb.write_string(pal.grat)
    sb.write_string("\" stroke-width=\"0.7\">\n")
    for i = 0; i < grat_regular.length(); i = i + 1 {
      let d = build_path_d(grat_regular[i], scale, cx, cy, mid_x, mid_y, false)
      if d.length() > 0 {
        sb.write_string("    <path d=\"")
        sb.write_string(d)
        sb.write_string("\"/>\n")
      }
    }
    sb.write_string("  </g>\n")
    if grat_equator.length() > 0 {
      sb.write_string("  <g id=\"equator\" fill=\"none\" stroke=\"")
      sb.write_string(pal.equator)
      sb.write_string("\" stroke-width=\"1.1\" stroke-dasharray=\"5 4\">\n")
      for i = 0; i < grat_equator.length(); i = i + 1 {
        let d = build_path_d(
          grat_equator[i],
          scale,
          cx,
          cy,
          mid_x,
          mid_y,
          false,
        )
        if d.length() > 0 {
          sb.write_string("    <path d=\"")
          sb.write_string(d)
          sb.write_string("\"/>\n")
        }
      }
      sb.write_string("  </g>\n")
    }
  }

  // Features (Land / Countries)
  sb.write_string("  <g id=\"features\" stroke-linejoin=\"round\">\n")
  for i = 0; i < feat_paths.length(); i = i + 1 {
    let (fid, fname, fill_ov, rings) = feat_paths[i]
    if rings.length() == 0 {
      continue
    }
    let is_hl = config.highlight_id.length() > 0 && fid == config.highlight_id
    let fill = match fill_ov {
      Some(c) => c
      None => if is_hl { pal.highlight_fill } else { pal.land_fill }
    }
    let stroke = if is_hl { pal.highlight_stroke } else { pal.land_stroke }
    let sw = if is_hl { "1.25" } else { "0.7" }
    let d_sb = StringBuilder()
    let mut has_seg = false
    for r = 0; r < rings.length(); r = r + 1 {
      let seg = build_path_d(rings[r], scale, cx, cy, mid_x, mid_y, true)
      if seg.length() > 0 {
        if has_seg {
          d_sb.write_string(" ")
        }
        d_sb.write_string(seg)
        has_seg = true
      }
    }
    if has_seg {
      let d_all = d_sb.to_string()
      sb.write_string("    <path data-id=\"")
      sb.write_string(xml_escape(fid))
      sb.write_string("\" data-name=\"")
      sb.write_string(xml_escape(fname))
      sb.write_string("\" fill-rule=\"evenodd\" fill=\"")
      sb.write_string(fill)
      sb.write_string("\" stroke=\"")
      sb.write_string(stroke)
      sb.write_string("\" stroke-width=\"")
      sb.write_string(sw)
      sb.write_string("\" d=\"")
      sb.write_string(d_all)
      sb.write_string("\"/>\n")
    }
  }
  sb.write_string("  </g>\n")

  // Optional Tissot Distortion Indicatrices (reusing pre-built CartoProjection)
  if config.show_tissot {
    match shared_cp {
      None => ()
      Some(cp) => {
        sb.write_string(
          "  <g id=\"tissot\" fill-opacity=\"0.24\" stroke-width=\"1.1\">\n",
        )
        let lats = [-60.0, -30.0, 0.0, 30.0, 60.0]
        let lons = [-150.0, -90.0, -30.0, 30.0, 90.0, 150.0]
        for la = 0; la < lats.length(); la = la + 1 {
          for lo = 0; lo < lons.length(); lo = lo + 1 {
            let fres : @distortion.DistortionFactors? = Some(
              @distortion.compute_factors_with(cp, params, lons[lo], lats[la]),
            ) catch {
              _ => None
            }
            match fres {
              Some(f) => {
                let er : Array[@types.Coord2D]? = Some(
                  @distortion.sample_tissot_ellipse_with(
                    cp,
                    params,
                    lons[lo],
                    lats[la],
                    420000.0,
                    24,
                  ),
                ) catch {
                  _ => None
                }
                match er {
                  Some(ring) => {
                    let d = build_path_d(
                      ring, scale, cx, cy, mid_x, mid_y, true,
                    )
                    let col = if f.max_angular_distortion_deg < 10.0 &&
                      (f.areal_scale - 1.0).abs() < 0.2 {
                      "#34d399"
                    } else if f.max_angular_distortion_deg < 35.0 {
                      "#f59e0b"
                    } else {
                      "#f43f5e"
                    }
                    sb.write_string("    <path fill=\"")
                    sb.write_string(col)
                    sb.write_string("\" stroke=\"")
                    sb.write_string(col)
                    sb.write_string("\" d=\"")
                    sb.write_string(d)
                    sb.write_string("\"/>\n")
                  }
                  None => ()
                }
              }
              None => ()
            }
          }
        }
        sb.write_string("  </g>\n")
      }
    }
  }
  if config.show_neatline {
    sb.write_string("  </g>\n")
  }

  // Cartographic Neatline & Graticule Coordinate Ticks
  if config.show_neatline {
    sb.write_string("  <g id=\"neatline\">\n")
    sb.write_string("    <rect x=\"")
    sb.write_string(fmt1(frame_x))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(frame_y))
    sb.write_string("\" width=\"")
    sb.write_string(fmt1(frame_w))
    sb.write_string("\" height=\"")
    sb.write_string(fmt1(frame_h))
    sb.write_string("\" fill=\"none\" stroke=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\" stroke-opacity=\"0.38\" stroke-width=\"1.1\"/>\n")
    sb.write_string("    <rect x=\"")
    sb.write_string(fmt1(frame_x - 3.0))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(frame_y - 3.0))
    sb.write_string("\" width=\"")
    sb.write_string(fmt1(frame_w + 6.0))
    sb.write_string("\" height=\"")
    sb.write_string(fmt1(frame_h + 6.0))
    sb.write_string("\" fill=\"none\" stroke=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\" stroke-opacity=\"0.18\" stroke-width=\"0.6\"/>\n")

    // Coordinate tick labels along neatline using pre-built CartoProjection
    match shared_cp {
      Some(cp) => {
        // Longitude ticks along bottom/top neatline
        let lon_offsets = [-120.0, -60.0, 0.0, 60.0, 120.0]
        let mut last_tx = -1.0e9
        for i = 0; i < lon_offsets.length(); i = i + 1 {
          let lon_v = @types.wrap_lon_deg(params.lon_0 + lon_offsets[i])
          let pt_opt : @types.Coord2D? = Some(
            cp.forward_deg(lon_v, params.lat_0.max(-50.0).min(50.0)),
          ) catch {
            _ => None
          }
          match pt_opt {
            Some(pt) => {
              let sx = cx + (pt.x - mid_x) * scale
              if !sx.is_nan() &&
                sx > frame_x + 28.0 &&
                sx < frame_x + frame_w - 28.0 &&
                (sx - last_tx).abs() > 54.0 {
                last_tx = sx
                sb.write_string("    <line x1=\"")
                sb.write_string(fmt1(sx))
                sb.write_string("\" y1=\"")
                sb.write_string(fmt1(frame_y + frame_h))
                sb.write_string("\" x2=\"")
                sb.write_string(fmt1(sx))
                sb.write_string("\" y2=\"")
                sb.write_string(fmt1(frame_y + frame_h + 4.5))
                sb.write_string("\" stroke=\"")
                sb.write_string(pal.text_muted)
                sb.write_string("\" stroke-width=\"0.8\"/>\n")
                sb.write_string("    <text x=\"")
                sb.write_string(fmt1(sx))
                sb.write_string("\" y=\"")
                sb.write_string(fmt1(frame_y + frame_h + 14.0))
                sb.write_string("\" text-anchor=\"middle\" fill=\"")
                sb.write_string(pal.text_muted)
                sb.write_string(
                  "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9.5\">",
                )
                sb.write_string(fmt_lon_label(lon_v))
                sb.write_string("</text>\n")
              }
            }
            None => ()
          }
        }
        // Latitude ticks along left neatline
        let lat_ticks = [-60.0, -30.0, 0.0, 30.0, 60.0]
        let mut last_ty = -1.0e9
        for i = 0; i < lat_ticks.length(); i = i + 1 {
          let lat_v = lat_ticks[i]
          let pt_opt : @types.Coord2D? = Some(
            cp.forward_deg(params.lon_0, lat_v),
          ) catch {
            _ => None
          }
          match pt_opt {
            Some(pt) => {
              let sy = cy - (pt.y - mid_y) * scale
              if !sy.is_nan() &&
                sy > frame_y + 18.0 &&
                sy < frame_y + frame_h - 18.0 &&
                (sy - last_ty).abs() > 26.0 {
                last_ty = sy
                sb.write_string("    <line x1=\"")
                sb.write_string(fmt1(frame_x - 4.5))
                sb.write_string("\" y1=\"")
                sb.write_string(fmt1(sy))
                sb.write_string("\" x2=\"")
                sb.write_string(fmt1(frame_x))
                sb.write_string("\" y2=\"")
                sb.write_string(fmt1(sy))
                sb.write_string("\" stroke=\"")
                sb.write_string(pal.text_muted)
                sb.write_string("\" stroke-width=\"0.8\"/>\n")
                sb.write_string("    <text x=\"")
                sb.write_string(fmt1(frame_x - 7.0))
                sb.write_string("\" y=\"")
                sb.write_string(fmt1(sy + 3.2))
                sb.write_string("\" text-anchor=\"end\" fill=\"")
                sb.write_string(pal.text_muted)
                sb.write_string(
                  "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9.5\">",
                )
                sb.write_string(fmt_lat_label(lat_v))
                sb.write_string("</text>\n")
              }
            }
            None => ()
          }
        }
      }
      None => ()
    }
    sb.write_string("  </g>\n")
  }

  // Dynamic Ground-True Scale Bar (computed from Tissot local scale at map center)
  if config.show_scale_bar {
    let sc_lon = match config.compass_lon {
      Some(v) => v
      None => params.lon_0
    }
    let sc_lat = match config.compass_lat {
      Some(v) => v.max(-80.0).min(80.0)
      None => params.lat_0.max(-80.0).min(80.0)
    }
    let local_factor = match shared_cp {
      None => 1.0
      Some(cp) =>
        try {
          let f = @distortion.compute_factors_with(cp, params, sc_lon, sc_lat)
          (0.5 * (f.tissot_a + f.tissot_b)).max(0.05)
        } catch {
          _ => 1.0
        }
    }
    let px_per_m = (scale * local_factor).max(1.0e-9)
    let raw_km = 140.0 / px_per_m / 1000.0
    let nice_km = snap_nice_km(raw_km)
    let bar_w = (nice_km * 1000.0 * px_per_m).max(56.0).min(210.0)
    let box_w = bar_w + 26.0
    let box_h = 38.0
    let bx = frame_x + 12.0
    let by = frame_y + frame_h - box_h - 10.0
    let seg_w = bar_w / 4.0
    let half_km = nice_km * 0.5
    sb.write_string("  <g id=\"scale-bar\">\n")
    sb.write_string("    <rect x=\"")
    sb.write_string(fmt1(bx))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(by))
    sb.write_string("\" width=\"")
    sb.write_string(fmt1(box_w))
    sb.write_string("\" height=\"")
    sb.write_string(fmt1(box_h))
    sb.write_string("\" rx=\"5\" fill=\"")
    sb.write_string(pal.bg)
    sb.write_string("\" fill-opacity=\"0.82\" stroke=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\" stroke-opacity=\"0.35\" stroke-width=\"0.8\"/>\n")
    for s = 0; s < 4; s = s + 1 {
      let fill_seg = if s % 2 == 0 { pal.text_main } else { pal.bg }
      sb.write_string("    <rect x=\"")
      sb.write_string(fmt1(bx + 13.0 + s.to_double() * seg_w))
      sb.write_string("\" y=\"")
      sb.write_string(fmt1(by + 16.0))
      sb.write_string("\" width=\"")
      sb.write_string(fmt1(seg_w))
      sb.write_string("\" height=\"6\" fill=\"")
      sb.write_string(fill_seg)
      sb.write_string("\" stroke=\"")
      sb.write_string(pal.text_main)
      sb.write_string("\" stroke-width=\"0.8\"/>\n")
    }
    sb.write_string("    <text x=\"")
    sb.write_string(fmt1(bx + 13.0))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(by + 12.0))
    sb.write_string("\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9\">0</text>\n",
    )
    sb.write_string("    <text x=\"")
    sb.write_string(fmt1(bx + 13.0 + 0.5 * bar_w))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(by + 12.0))
    sb.write_string("\" text-anchor=\"middle\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9\">",
    )
    sb.write_string(fmt_compact_num(half_km))
    sb.write_string("</text>\n")
    sb.write_string("    <text x=\"")
    sb.write_string(fmt1(bx + 13.0 + bar_w))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(by + 12.0))
    sb.write_string("\" text-anchor=\"end\" fill=\"")
    sb.write_string(pal.text_main)
    sb.write_string(
      "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9\" font-weight=\"600\">",
    )
    sb.write_string(fmt_compact_num(nice_km))
    sb.write_string(" km</text>\n")
    sb.write_string("    <text x=\"")
    sb.write_string(fmt1(bx + 13.0))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(by + 33.0))
    sb.write_string("\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"8.5\">Scale @ ",
    )
    sb.write_string(fmt_lat_label(sc_lat))
    sb.write_string("</text>\n")
    sb.write_string("  </g>\n")
  }

  // True-North Compass Rose with Meridian Convergence Angle (gamma)
  if config.show_compass {
    let c_lon = match config.compass_lon {
      Some(v) => v
      None => params.lon_0
    }
    let c_lat = match config.compass_lat {
      Some(v) => v.max(-80.0).min(80.0)
      None => params.lat_0.max(-80.0).min(80.0)
    }
    let conv_deg = match shared_cp {
      None => 0.0
      Some(cp) =>
        try {
          let f = @distortion.compute_factors_with(cp, params, c_lon, c_lat)
          if f.meridian_convergence_deg.is_nan() ||
            f.meridian_convergence_deg.is_inf() {
            0.0
          } else {
            f.meridian_convergence_deg
          }
        } catch {
          _ => 0.0
        }
    }
    let rx = frame_x + frame_w - 40.0
    let ry = frame_y + 40.0
    sb.write_string("  <g id=\"compass\" data-convergence-deg=\"")
    sb.write_string(fmt1(conv_deg))
    sb.write_string("\">\n")
    sb.write_string("    <circle cx=\"")
    sb.write_string(fmt1(rx))
    sb.write_string("\" cy=\"")
    sb.write_string(fmt1(ry))
    sb.write_string("\" r=\"26\" fill=\"")
    sb.write_string(pal.bg)
    sb.write_string("\" fill-opacity=\"0.82\" stroke=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\" stroke-opacity=\"0.4\" stroke-width=\"0.9\"/>\n")
    // Faint vertical Grid North reference line
    sb.write_string("    <line x1=\"")
    sb.write_string(fmt1(rx))
    sb.write_string("\" y1=\"")
    sb.write_string(fmt1(ry - 21.0))
    sb.write_string("\" x2=\"")
    sb.write_string(fmt1(rx))
    sb.write_string("\" y2=\"")
    sb.write_string(fmt1(ry + 18.0))
    sb.write_string("\" stroke=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" stroke-opacity=\"0.45\" stroke-width=\"0.7\" stroke-dasharray=\"2 2\"/>\n",
    )
    // True-North pointer rotated by meridian convergence gamma
    sb.write_string("    <g transform=\"translate(")
    sb.write_string(fmt1(rx))
    sb.write_string(",")
    sb.write_string(fmt1(ry))
    sb.write_string(") rotate(")
    sb.write_string(fmt1(conv_deg))
    sb.write_string(")\">\n")
    sb.write_string("      <polygon points=\"0,-18 5.5,2 0,-2\" fill=\"")
    sb.write_string(pal.ocean_stroke)
    sb.write_string("\"/>\n")
    sb.write_string("      <polygon points=\"0,-18 -5.5,2 0,-2\" fill=\"")
    sb.write_string(pal.text_main)
    sb.write_string("\"/>\n")
    sb.write_string("      <polygon points=\"0,15 4,2 0,-2 -4,2\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string("\" fill-opacity=\"0.65\"/>\n")
    sb.write_string(
      "      <text x=\"0\" y=\"-19.5\" text-anchor=\"middle\" fill=\"",
    )
    sb.write_string(pal.text_main)
    sb.write_string(
      "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"8.5\" font-weight=\"700\">N</text>\n",
    )
    sb.write_string("    </g>\n")
    let sign_prefix = if conv_deg > 0.05 { "+" } else { "" }
    sb.write_string("    <text x=\"")
    sb.write_string(fmt1(rx))
    sb.write_string("\" y=\"")
    sb.write_string(fmt1(ry + 36.0))
    sb.write_string("\" text-anchor=\"middle\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"8.5\">γ=",
    )
    sb.write_string(sign_prefix)
    sb.write_string(fmt1(conv_deg))
    sb.write_string("°</text>\n")
    sb.write_string("  </g>\n")
  }

  // Title & Subtitle
  if config.title.length() > 0 {
    sb.write_string("  <text x=\"24\" y=\"30\" fill=\"")
    sb.write_string(pal.text_main)
    sb.write_string(
      "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"16\" font-weight=\"700\">",
    )
    sb.write_string(xml_escape(config.title))
    sb.write_string("</text>\n")
    let sub = if config.subtitle.length() > 0 {
      config.subtitle
    } else {
      "proj=" +
      params.proj +
      " | lon_0=" +
      fmt1(params.lon_0) +
      " | lat_0=" +
      fmt1(params.lat_0) +
      " | gamma=" +
      fmt1(params.gamma)
    }
    sb.write_string("  <text x=\"")
    sb.write_string(fmt1(config.width - 24.0))
    sb.write_string("\" y=\"30\" text-anchor=\"end\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"12\">",
    )
    sb.write_string(xml_escape(sub))
    sb.write_string("</text>\n")
  }

  // Stepped Choropleth Color Legend (when thematic classification is attached)
  match config.choropleth {
    Some(cb) if cb.colors.length() > 0 => {
      let k = cb.colors.length()
      let swatch_w = (360.0 / k.to_double()).min(72.0).max(34.0)
      let total_w = swatch_w * k.to_double()
      let lx = 0.5 * (config.width - total_w)
      let ly = config.height - 46.0
      sb.write_string("  <g id=\"choropleth-legend\">\n")
      let l_title = if config.choropleth_title.length() > 0 {
        config.choropleth_title
      } else {
        "Choropleth"
      }
      let unit_sfx = if config.choropleth_unit.length() > 0 {
        " (" + config.choropleth_unit + ")"
      } else {
        ""
      }
      let gvf_pct = ((cb.gvf * 1000.0).round() / 10.0).to_string()
      sb.write_string("    <text x=\"")
      sb.write_string(fmt1(lx))
      sb.write_string("\" y=\"")
      sb.write_string(fmt1(ly - 6.0))
      sb.write_string("\" fill-rule=\"evenodd\" fill=\"")
      sb.write_string(pal.text_main)
      sb.write_string(
        "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"10.5\" font-weight=\"600\">",
      )
      sb.write_string(xml_escape(l_title + unit_sfx))
      sb.write_string("</text>\n")
      sb.write_string("    <text x=\"")
      sb.write_string(fmt1(lx + total_w))
      sb.write_string("\" y=\"")
      sb.write_string(fmt1(ly - 6.0))
      sb.write_string("\" text-anchor=\"end\" fill=\"")
      sb.write_string(pal.text_muted)
      sb.write_string(
        "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9.5\">",
      )
      sb.write_string(xml_escape(class_method_label(cb.scheme)))
      sb.write_string(" · GVF ")
      sb.write_string(gvf_pct)
      sb.write_string("%</text>\n")
      for c = 0; c < k; c = c + 1 {
        let sx = lx + c.to_double() * swatch_w
        sb.write_string("    <rect x=\"")
        sb.write_string(fmt1(sx))
        sb.write_string("\" y=\"")
        sb.write_string(fmt1(ly))
        sb.write_string("\" width=\"")
        sb.write_string(fmt1(swatch_w))
        sb.write_string("\" height=\"12\" fill=\"")
        sb.write_string(xml_escape(cb.colors[c]))
        sb.write_string("\" stroke=\"")
        sb.write_string(pal.bg)
        sb.write_string("\" stroke-width=\"0.7\"/>\n")
      }
      for b = 0; b <= k && b < cb.bounds.length(); b = b + 1 {
        let bx = lx + b.to_double() * swatch_w
        sb.write_string("    <text x=\"")
        sb.write_string(fmt1(bx))
        sb.write_string("\" y=\"")
        sb.write_string(fmt1(ly + 24.0))
        sb.write_string("\" text-anchor=\"middle\" fill=\"")
        sb.write_string(pal.text_muted)
        sb.write_string(
          "\" font-family=\"ui-monospace,Consolas,monospace\" font-size=\"9\">",
        )
        sb.write_string(fmt_compact_num(cb.bounds[b]))
        sb.write_string("</text>\n")
      }
      sb.write_string("  </g>\n")
    }
    _ => ()
  }

  if config.show_legend {
    sb.write_string("  <text x=\"24\" y=\"")
    sb.write_string(fmt1(config.height - 10.0))
    sb.write_string("\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"10\">Compiled headlessly by moonproj (Pure MoonBit Cartography Engine)</text>\n",
    )
  }

  sb.write_string("</svg>\n")
  sb.to_string()
}

///|
/// High-level convenience compiler: classifies feature values using Fisher-Jenks / Quantile /
/// Equal-Interval, colors features accordingly, and emits a publication-grade choropleth SVG
/// complete with stepped legend, dynamic ground scale bar, convergence compass, and neatline.
pub fn render_choropleth_svg(
  params : @types.ProjParams,
  features : Array[@types.CartoFeature],
  spec : ChoroplethSpec,
  config~ : SvgMapConfig = SvgMapConfig::default(),
) -> (String, ClassBreaks) raise @types.ProjError {
  let (themed_features, breaks) = apply_choropleth(features, spec)
  let merged_cfg : SvgMapConfig = {
    ..config,
    choropleth: Some(breaks),
    choropleth_title: if config.choropleth_title.length() > 0 {
      config.choropleth_title
    } else {
      spec.legend_title
    },
    choropleth_unit: if config.choropleth_unit.length() > 0 {
      config.choropleth_unit
    } else {
      spec.unit
    },
  }
  let svg = render_svg_map(params, themed_features, config=merged_cfg)
  (svg, breaks)
}
