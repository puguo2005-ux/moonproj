///|
/// Pure MoonBit Cartographic Rendering Pipeline & Synchronized Projection Morphing:
/// Executes `Rotation3D -> Spherical / Antimeridian / 6-Lobe Clipping -> Adaptive Great-Circle Resampling -> Projection`
/// for any of the 27 projections, usable by headless SVG compilation, CLI, JS ESM, and Wasm-GC.

///|
/// Return the spherical small-circle clip angle (degrees) for azimuthal projections,
/// or `None` for antimeridian / interrupted lobe projections.
pub fn clip_angle_for_proj(proj_id : String) -> Double? {
  match proj_id {
    "ortho" => Some(89.6)
    "gnom" => Some(62.0)
    "stere" => Some(138.0)
    "laea" => Some(170.0)
    "aeqd" => Some(170.0)
    _ => None
  }
}

///|
/// Return safe `(min_lat, max_lat, limit_dlon)` clipping bounds for non-azimuthal projections.
pub fn strip_bounds_for_proj(proj_id : String) -> (Double, Double, Double) {
  match proj_id {
    "merc" | "webmerc" => (-85.0, 85.0, 179.92)
    "tmerc" | "utm" => (-84.0, 84.0, 74.0)
    "cass" => (-84.0, 84.0, 72.0)
    "poly" => (-84.0, 84.0, 140.0)
    "lcc" => (-80.0, 86.0, 179.92)
    "aea" | "eqdc" => (-86.0, 88.0, 179.92)
    "vandg" => (-87.0, 87.0, 179.92)
    _ => (-89.2, 89.2, 179.92)
  }
}

///|
/// Build the centered base projection (`lon_0=0, lat_0=0, gamma=0`) and corresponding
/// 3-axis `Rotation3D` so clipping always runs cleanly in canonical rotated coordinates!
pub fn split_rotation_and_base(
  params : @types.ProjParams,
) -> (@rotation.Rotation3D, @projections.Projection) raise @types.ProjError {
  if params.proj == "spilhaus" {
    return (
      @rotation.Rotation3D::identity(),
      @projections.Projection::from_params(params),
    )
  }
  // For conic projections, preserve native lat_0/lat_1/lat_2 and rotate only longitude (+ optional roll)
  let is_conic = match params.proj {
    "lcc" | "aea" | "eqdc" | "poly" => true
    _ => false
  }
  let rot = if is_conic {
    @rotation.Rotation3D::from_center(
      params.lon_0,
      center_lat=0.0,
      roll_gamma=params.gamma,
    )
  } else {
    @rotation.Rotation3D::from_center(
      params.lon_0,
      center_lat=params.lat_0,
      roll_gamma=params.gamma,
    )
  }
  let base_params = @types.ProjParams::new(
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
  )
  let base_proj = @projections.Projection::from_params(base_params)
  (rot, base_proj)
}

///|
fn project_rotated_deg(
  base_proj : @projections.Projection,
  lon_deg : Double,
  lat_deg : Double,
) -> @types.Coord2D? {
  try {
    let p = base_proj.forward(
      @types.deg_to_rad(lon_deg),
      @types.deg_to_rad(lat_deg),
    )
    if !p.x.is_nan() && !p.y.is_nan() && !p.x.is_inf() && !p.y.is_inf() {
      Some(p)
    } else {
      None
    }
  } catch {
    _ => None
  }
}

///|
/// Goode Homolosine 6-lobe definitions `(lon_min, lon_max, lat_min, lat_max)`.
/// Inset by 1e-5 deg on internal interruption seams so clipped boundary vertices
/// strictly evaluate inside their assigned lobe without jumping across cuts!
let goode_lobes : Array[(Double, Double, Double, Double)] = [
  (-179.9, -40.00001, 0.00001, 89.2),
  (-39.99999, 179.9, 0.00001, 89.2),
  (-179.9, -100.00001, -89.2, -0.00001),
  (-99.99999, -20.00001, -89.2, -0.00001),
  (-19.99999, 79.99999, -89.2, -0.00001),
  (80.00001, 179.9, -89.2, -0.00001),
]

///|
/// Clip, adaptively resample, and project a closed geographic polygon ring through
/// any of the 27 projections (handling spherical horizon clipping, antimeridian splitting,
/// polar-cap closure, and Goode 6-lobe interruption cuts automatically).
pub fn clip_and_project_polygon(
  params : @types.ProjParams,
  ring : Array[@types.Coord2D],
  tolerance_m~ : Double = 35000.0,
  max_depth~ : Int32 = 5,
) -> Array[Array[@types.Coord2D]] raise @types.ProjError {
  let (rot, base_proj) = split_rotation_and_base(params)
  if params.proj == "spilhaus" {
    // Spilhaus wraps conformally onto a square; split rings cleanly across outer perimeter seams
    let max_jump = params.datum.ellipsoid.a * 1.35 / params.to_meter
    let pieces : Array[Array[@types.Coord2D]] = []
    let mut cur : Array[@types.Coord2D] = []
    for i = 0; i < ring.length(); i = i + 1 {
      match project_rotated_deg(base_proj, ring[i].x, ring[i].y) {
        Some(p) => {
          if cur.length() > 0 {
            let prev = cur[cur.length() - 1]
            if @math.hypot(p.x - prev.x, p.y - prev.y) > max_jump {
              if cur.length() >= 3 {
                pieces.push(cur)
              }
              cur = [p]
              continue
            }
          }
          cur.push(p)
        }
        None => ()
      }
    }
    if cur.length() >= 3 {
      pieces.push(cur)
    }
    return pieces
  }
  let clipped_rings : Array[Array[@types.Coord2D]] = if params.proj == "goode" {
    let acc : Array[Array[@types.Coord2D]] = []
    for i = 0; i < goode_lobes.length(); i = i + 1 {
      let (x0, x1, y0, y1) = goode_lobes[i]
      let pieces = @clip.clip_polygon_lobe(ring, rot, x0, x1, y0, y1)
      for j = 0; j < pieces.length(); j = j + 1 {
        acc.push(pieces[j])
      }
    }
    acc
  } else {
    match clip_angle_for_proj(params.proj) {
      Some(angle) => @clip.clip_polygon_circle(ring, rot, angle)
      None => {
        let (min_lat, max_lat, limit_dlon) = strip_bounds_for_proj(params.proj)
        @clip.clip_polygon_antimeridian(
          ring,
          rot,
          min_lat~,
          max_lat~,
          limit_dlon~,
        )
      }
    }
  }
  let out : Array[Array[@types.Coord2D]] = []
  let proj_fn = (lo : Double, la : Double) => {
    project_rotated_deg(base_proj, lo, la)
  }
  for i = 0; i < clipped_rings.length(); i = i + 1 {
    let projected = @resample.resample_polygon(
      clipped_rings[i],
      proj_fn,
      tolerance=tolerance_m,
      max_depth~,
    )
    if projected.length() >= 3 {
      out.push(projected)
    }
  }
  out
}

///|
/// Clip, adaptively resample, and project an open geographic polyline (e.g. graticule or geodesic route).
pub fn clip_and_project_polyline(
  params : @types.ProjParams,
  line : Array[@types.Coord2D],
  tolerance_m~ : Double = 45000.0,
  max_depth~ : Int32 = 4,
) -> Array[Array[@types.Coord2D]] raise @types.ProjError {
  let (rot, base_proj) = split_rotation_and_base(params)
  if params.proj == "spilhaus" {
    let max_jump = params.datum.ellipsoid.a * 1.2 / params.to_meter
    let segs : Array[Array[@types.Coord2D]] = []
    let mut cur : Array[@types.Coord2D] = []
    for i = 0; i < line.length(); i = i + 1 {
      match project_rotated_deg(base_proj, line[i].x, line[i].y) {
        Some(p) => {
          if cur.length() > 0 {
            let prev = cur[cur.length() - 1]
            if @math.hypot(p.x - prev.x, p.y - prev.y) > max_jump {
              if cur.length() >= 2 {
                segs.push(cur)
              }
              cur = [p]
              continue
            }
          }
          cur.push(p)
        }
        None => {
          if cur.length() >= 2 {
            segs.push(cur)
          }
          cur = []
        }
      }
    }
    if cur.length() >= 2 {
      segs.push(cur)
    }
    return segs
  }
  let clipped_segs : Array[Array[@types.Coord2D]] = if params.proj == "goode" {
    let base_segs = @clip.clip_polyline_antimeridian(
      line,
      rot,
      min_lat=-89.2,
      max_lat=89.2,
      limit_dlon=179.9,
    )
    let acc : Array[Array[@types.Coord2D]] = []
    for i = 0; i < goode_lobes.length(); i = i + 1 {
      let (x0, x1, y0, y1) = goode_lobes[i]
      let lbox = @types.BBox::new(x0, y0, x1, y1)
      for s = 0; s < base_segs.length(); s = s + 1 {
        let sub = @clip.clip_polyline_extent(base_segs[s], lbox)
        for k = 0; k < sub.length(); k = k + 1 {
          acc.push(sub[k])
        }
      }
    }
    acc
  } else {
    match clip_angle_for_proj(params.proj) {
      Some(angle) => @clip.clip_polyline_circle(line, rot, angle)
      None => {
        let (min_lat, max_lat, limit_dlon) = strip_bounds_for_proj(params.proj)
        @clip.clip_polyline_antimeridian(
          line,
          rot,
          min_lat~,
          max_lat~,
          limit_dlon~,
        )
      }
    }
  }
  let out : Array[Array[@types.Coord2D]] = []
  let proj_fn = (lo : Double, la : Double) => {
    project_rotated_deg(base_proj, lo, la)
  }
  for i = 0; i < clipped_segs.length(); i = i + 1 {
    let projected = @resample.resample_polyline(
      clipped_segs[i],
      proj_fn,
      tolerance=tolerance_m,
      max_depth~,
    )
    if projected.length() >= 2 {
      out.push(projected)
    }
  }
  out
}

///|
/// Cubic ease-in-out curve for smooth projection morphing transitions (`t in [0, 1]`).
pub fn cubic_ease_inout(t : Double) -> Double {
  let u = @types.clamp(t, 0.0, 1.0)
  if u < 0.5 {
    4.0 * u * u * u
  } else {
    let k = -2.0 * u + 2.0
    1.0 - k * k * k / 2.0
  }
}

///|
/// Synchronized flat coordinate morphing between two projected coordinate buffers
/// `from_xy` and `to_xy` (`[x0, y0, x1, y1, ...]`) at progress `t in [0, 1]`.
pub fn morph_coords_flat(
  from_xy : Array[Double],
  to_xy : Array[Double],
  t : Double,
) -> Array[Double] {
  let n = from_xy.length().min(to_xy.length())
  let e = cubic_ease_inout(t)
  let inv_e = 1.0 - e
  let out : Array[Double] = Array::make(n, 0.0)
  for i = 0; i < n; i = i + 1 {
    let a = from_xy[i]
    let b = to_xy[i]
    if a.is_nan() || b.is_nan() {
      out[i] = if e < 0.5 { a } else { b }
    } else {
      out[i] = a * inv_e + b * e
    }
  }
  out
}
