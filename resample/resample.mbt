///|
/// Pure MoonBit Adaptive Great-Circle Curve Resampling (`d3-geo` recursive midpoint subdivision)
/// and Parametric Graticule / Outline Generator.

///|
fn resample_segment_rec(
  a : @types.Coord2D,
  pa : @types.Coord2D,
  b : @types.Coord2D,
  pb : @types.Coord2D,
  project : (Double, Double) -> @types.Coord2D?,
  delta2 : Double,
  depth : Int32,
  out : Array[@types.Coord2D],
) -> Unit {
  if depth <= 0 {
    return
  }
  let dx = pb.x - pa.x
  let dy = pb.y - pa.y
  let d2 = dx * dx + dy * dy
  if d2 <= 4.0 * delta2 {
    return
  }
  let mid = @types.great_circle_midpoint(a, b)
  match project(mid.x, mid.y) {
    None => ()
    Some(pm) => {
      if pm.x.is_nan() || pm.y.is_nan() || pm.x.is_inf() || pm.y.is_inf() {
        return
      }
      // Perpendicular squared distance from projected midpoint pm to chord (pa -> pb)
      let dx2 = pm.x - pa.x
      let dy2 = pm.y - pa.y
      let dz = dy * dx2 - dx * dy2
      let perp2 = dz * dz / d2
      // Also check longitudinal asymmetry (d3-geo cosMinDistance / midpoint drift guard)
      let t = (dx2 * dx + dy2 * dy) / d2
      let need_subdivide = perp2 > delta2 || (t - 0.5).abs() > 0.3
      if need_subdivide {
        resample_segment_rec(a, pa, mid, pm, project, delta2, depth - 1, out)
        out.push(pm)
        resample_segment_rec(mid, pm, b, pb, project, delta2, depth - 1, out)
      }
    }
  }
}

///|
/// Adaptively project & resample a geographic polyline `(lon_deg, lat_deg)` into projected coordinates.
/// Automatically inserts great-circle midpoints wherever projected curve deviation exceeds `tolerance`
/// (in projected units, e.g. meters or pixels), up to `max_depth` recursive bisections.
pub fn resample_polyline(
  pts : Array[@types.Coord2D],
  project : (Double, Double) -> @types.Coord2D?,
  tolerance~ : Double = 25000.0,
  max_depth~ : Int32 = 6,
) -> Array[@types.Coord2D] {
  let n = pts.length()
  if n == 0 {
    return []
  }
  let delta2 = tolerance * tolerance
  let out : Array[@types.Coord2D] = []
  let mut prev_geo : @types.Coord2D? = None
  let mut prev_proj : @types.Coord2D? = None
  for i = 0; i < n; i = i + 1 {
    let g = pts[i]
    match project(g.x, g.y) {
      Some(p) if !p.x.is_nan() &&
        !p.y.is_nan() &&
        !p.x.is_inf() &&
        !p.y.is_inf() => {
        match (prev_geo, prev_proj) {
          (Some(ga), Some(pa)) =>
            resample_segment_rec(ga, pa, g, p, project, delta2, max_depth, out)
          _ => ()
        }
        out.push(p)
        prev_geo = Some(g)
        prev_proj = Some(p)
      }
      _ => {
        prev_geo = None
        prev_proj = None
      }
    }
  }
  out
}

///|
/// Adaptively project & resample a closed geographic polygon ring into projected coordinates.
pub fn resample_polygon(
  ring : Array[@types.Coord2D],
  project : (Double, Double) -> @types.Coord2D?,
  tolerance~ : Double = 25000.0,
  max_depth~ : Int32 = 6,
) -> Array[@types.Coord2D] {
  let out = resample_polyline(ring, project, tolerance~, max_depth~)
  if out.length() >= 3 {
    let first = out[0]
    let last = out[out.length() - 1]
    if (first.x - last.x).abs() > 1.0e-6 || (first.y - last.y).abs() > 1.0e-6 {
      out.push(first)
    }
  }
  out
}

///|
/// Parametric graticule collections emitted by `Graticule::generate`.
#derive(Debug, Eq)
pub(all) struct GraticuleLines {
  regular : Array[Array[@types.Coord2D]]
  equator : Array[Array[@types.Coord2D]]
  special : Array[Array[@types.Coord2D]]
}

///|
/// Generate configurable global meridians, parallels, equator, tropics (±23.436°),
/// and polar circles (±66.564°) in pure MoonBit.
pub fn generate_graticule(
  step_lon~ : Double = 30.0,
  step_lat~ : Double = 30.0,
  max_lat~ : Double = 84.0,
  sample_deg~ : Double = 4.0,
) -> GraticuleLines {
  let regular : Array[Array[@types.Coord2D]] = []
  let equator : Array[Array[@types.Coord2D]] = []
  let special : Array[Array[@types.Coord2D]] = []

  // Meridians
  let mut lon = -180.0
  while lon < 180.0 - 1.0e-6 {
    let line : Array[@types.Coord2D] = []
    let mut lat = -max_lat
    while lat <= max_lat + 1.0e-6 {
      line.push(@types.Coord2D::new(lon, lat.min(max_lat)))
      lat = lat + sample_deg
    }
    regular.push(line)
    lon = lon + step_lon
  }

  // Parallels
  let mut lat = -60.0
  while lat <= 60.0 + 1.0e-6 {
    let line : Array[@types.Coord2D] = []
    let mut lo = -180.0
    while lo <= 180.0 + 1.0e-6 {
      line.push(@types.Coord2D::new(lo.min(180.0), lat))
      lo = lo + sample_deg
    }
    if lat.abs() < 1.0e-6 {
      equator.push(line)
    } else {
      regular.push(line)
    }
    lat = lat + step_lat
  }

  // Tropics & Polar Circles
  let specials = [-66.564, -23.436, 23.436, 66.564]
  for s = 0; s < specials.length(); s = s + 1 {
    let slat = specials[s]
    if slat.abs() <= max_lat {
      let line : Array[@types.Coord2D] = []
      let mut lo = -180.0
      while lo <= 180.0 + 1.0e-6 {
        line.push(@types.Coord2D::new(lo.min(180.0), slat))
        lo = lo + sample_deg
      }
      special.push(line)
    }
  }

  { regular, equator, special, }
}

///|
/// Generate a closed rotated spherical outline ring (`±179.9° × [-max_lat, +max_lat]`)
/// for ocean backdrop rendering on global projections.
pub fn generate_sphere_outline(
  max_lat~ : Double = 89.4,
  step_deg~ : Double = 3.0,
) -> Array[@types.Coord2D] {
  let ring : Array[@types.Coord2D] = []
  let lim = 179.9
  // West edge: south -> north
  let mut lat = -max_lat
  while lat <= max_lat + 1.0e-6 {
    ring.push(@types.Coord2D::new(-lim, lat.min(max_lat)))
    lat = lat + step_deg
  }
  // North edge: west -> east
  let mut lon = -lim
  while lon <= lim + 1.0e-6 {
    ring.push(@types.Coord2D::new(lon.min(lim), max_lat))
    lon = lon + 10.0
  }
  // East edge: north -> south
  lat = max_lat
  while lat >= -max_lat - 1.0e-6 {
    ring.push(@types.Coord2D::new(lim, lat.max(-max_lat)))
    lat = lat - step_deg
  }
  // South edge: east -> west
  lon = lim
  while lon >= -lim - 1.0e-6 {
    ring.push(@types.Coord2D::new(lon.max(-lim), -max_lat))
    lon = lon - 10.0
  }
  ring.push(ring[0])
  ring
}

///|
/// Generate the 6 lobe boundary outlines for Interrupted Goode Homolosine
/// (2 northern lobes: `[-180,-40]`, `[-40,180]`; 4 southern lobes: `[-180,-100]`, `[-100,-20]`, `[-20,80]`, `[80,180]`).
pub fn generate_goode_lobe_outlines() -> Array[Array[@types.Coord2D]] {
  let lobes : Array[(Double, Double, Double, Double)] = [
    (-179.9, -40.00001, 0.00001, 89.2),
    (-39.99999, 179.9, 0.00001, 89.2),
    (-179.9, -100.00001, -89.2, -0.00001),
    (-99.99999, -20.00001, -89.2, -0.00001),
    (-19.99999, 79.99999, -89.2, -0.00001),
    (80.00001, 179.9, -89.2, -0.00001),
  ]
  let out : Array[Array[@types.Coord2D]] = []
  for i = 0; i < lobes.length(); i = i + 1 {
    let (x0, x1, y0, y1) = lobes[i]
    let ring : Array[@types.Coord2D] = []
    let mut y = y0
    while y <= y1 + 1.0e-6 {
      ring.push(@types.Coord2D::new(x0, y.min(y1)))
      y = y + 3.0
    }
    let mut x = x0
    while x <= x1 + 1.0e-6 {
      ring.push(@types.Coord2D::new(x.min(x1), y1))
      x = x + 6.0
    }
    y = y1
    while y >= y0 - 1.0e-6 {
      ring.push(@types.Coord2D::new(x1, y.max(y0)))
      y = y - 3.0
    }
    x = x1
    while x >= x0 - 1.0e-6 {
      ring.push(@types.Coord2D::new(x.max(x0), y0))
      x = x - 6.0
    }
    ring.push(ring[0])
    out.push(ring)
  }
  out
}
