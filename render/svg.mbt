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
  r.to_string()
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
  let top_margin = if config.title.length() > 0 { 52.0 } else { config.padding }
  let bot_margin = if config.show_legend { 38.0 } else { config.padding }
  let avail_w = (config.width - 2.0 * config.padding).max(100.0)
  let avail_h = (config.height - top_margin - bot_margin).max(100.0)
  let scale = (avail_w / bw).min(avail_h / bh)
  let mid_x = 0.5 * (bounds[0] + bounds[2])
  let mid_y = 0.5 * (bounds[1] + bounds[3])
  let cx = 0.5 * config.width
  let cy = top_margin + 0.5 * avail_h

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

  // Background
  sb.write_string("  <rect width=\"100%\" height=\"100%\" fill=\"")
  sb.write_string(pal.bg)
  sb.write_string("\"/>\n")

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
      sb.write_string("\" fill=\"")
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

  // Optional Tissot Distortion Indicatrices
  if config.show_tissot {
    sb.write_string(
      "  <g id=\"tissot\" fill-opacity=\"0.24\" stroke-width=\"1.1\">\n",
    )
    let lats = [-60.0, -30.0, 0.0, 30.0, 60.0]
    let lons = [-150.0, -90.0, -30.0, 30.0, 90.0, 150.0]
    for la = 0; la < lats.length(); la = la + 1 {
      for lo = 0; lo < lons.length(); lo = lo + 1 {
        let fres : @distortion.DistortionFactors? = Some(
          @distortion.compute_factors(params, lons[lo], lats[la]),
        ) catch {
          _ => None
        }
        match fres {
          Some(f) => {
            let er : Array[@types.Coord2D]? = Some(
              @distortion.sample_tissot_ellipse(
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
                let d = build_path_d(ring, scale, cx, cy, mid_x, mid_y, true)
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

  // Title & Cartographic Legend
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

  if config.show_legend {
    sb.write_string("  <text x=\"24\" y=\"")
    sb.write_string(fmt1(config.height - 14.0))
    sb.write_string("\" fill=\"")
    sb.write_string(pal.text_muted)
    sb.write_string(
      "\" font-family=\"system-ui,-apple-system,sans-serif\" font-size=\"11\">Compiled headlessly by moonproj (Pure MoonBit Cartography Engine)</text>\n",
    )
  }

  sb.write_string("</svg>\n")
  sb.to_string()
}
