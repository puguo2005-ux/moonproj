///|
/// Pure MoonBit Spherical & Antimeridian Topology Clipping Engine (`d3-geo` clipping algorithms):
/// - Spherical small-circle clipping (`clip_polygon_circle`, `clip_polyline_circle`) with limb-arc closure
/// - Antimeridian ±180° topological polygon splitting (`clip_polygon_antimeridian`) with polar-cap Antarctica handling
/// - Multi-lobe interrupted clipping (`clip_polygon_lobe`) for Goode Homolosine & interrupted world maps
/// - 2D planar viewport clipping (`clip_polygon_extent`, `clip_polyline_extent`)

///|
fn strip_closing_vertex(ring : Array[@types.Coord2D]) -> Array[@types.Coord2D] {
  let n = ring.length()
  if n >= 2 &&
    (ring[0].x - ring[n - 1].x).abs() < 1.0e-9 &&
    (ring[0].y - ring[n - 1].y).abs() < 1.0e-9 {
    let out : Array[@types.Coord2D] = []
    for i = 0; i < n - 1; i = i + 1 {
      out.push(ring[i])
    }
    out
  } else {
    ring.copy()
  }
}

///|
fn close_ring(pts : Array[@types.Coord2D]) -> Array[@types.Coord2D] {
  let out = pts.copy()
  if out.length() >= 3 {
    let first = out[0]
    let last = out[out.length() - 1]
    if (first.x - last.x).abs() > 1.0e-9 || (first.y - last.y).abs() > 1.0e-9 {
      out.push(first)
    }
  }
  out
}

///|
/// Clip a closed geographic polygon ring against a spherical small circle of angular radius
/// `clip_angle_deg` (e.g. `89.8` for 3D Orthographic horizon, `64.0` for Gnomonic, `142.0` for Stereographic,
/// `172.0` for LAEA/AEQD) centered at `(0, 0)` in rotated spherical coordinates (`rot`).
/// Automatically inserts interpolated great-circle limb arc segments where edges exit & re-enter the horizon.
pub fn clip_polygon_circle(
  ring : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  clip_angle_deg : Double,
) -> Array[Array[@types.Coord2D]] {
  let clean = strip_closing_vertex(ring)
  let n = clean.length()
  if n < 3 {
    return []
  }
  let min_cos_c = @math.cos(
    @types.deg_to_rad(@types.clamp(clip_angle_deg, 5.0, 179.0)),
  )
  let r_limb = (1.0 - min_cos_c * min_cos_c).max(0.0).sqrt()

  // Rotate vertices to unit sphere centered at +X axis (rotated lon=0, lat=0)
  let vecs : Array[@types.Vec3] = []
  let mut all_in = true
  let mut any_in = false
  for i = 0; i < n; i = i + 1 {
    let rv = rot.forward_vec3(@types.lonlat_to_vec3(clean[i].x, clean[i].y))
    vecs.push(rv)
    if rv.x >= min_cos_c {
      any_in = true
    } else {
      all_in = false
    }
  }
  if !any_in {
    return []
  }
  if all_in {
    let out : Array[@types.Coord2D] = []
    for i = 0; i < n; i = i + 1 {
      out.push(@types.vec3_to_lonlat(vecs[i]))
    }
    return [close_ring(out)]
  }

  // Exact 3D half-space Sutherland-Hodgman clip against plane x >= min_cos_c
  let clipped_v : Array[@types.Vec3] = []
  let clipped_limb : Array[Bool] = []
  let mut prev_v = vecs[n - 1]
  let mut prev_d = prev_v.x - min_cos_c
  let mut prev_in = prev_d >= 0.0

  for i = 0; i < n; i = i + 1 {
    let cur_v = vecs[i]
    let cur_d = cur_v.x - min_cos_c
    let cur_in = cur_d >= 0.0
    if cur_in != prev_in {
      let denom = prev_d - cur_d
      let t = if denom.abs() > 1.0e-15 { prev_d / denom } else { 0.5 }
      let iv = @types.Vec3::new(
        prev_v.x + t * (cur_v.x - prev_v.x),
        prev_v.y + t * (cur_v.y - prev_v.y),
        prev_v.z + t * (cur_v.z - prev_v.z),
      ).normalize()
      clipped_v.push(iv)
      clipped_limb.push(true)
    }
    if cur_in {
      clipped_v.push(cur_v)
      clipped_limb.push(false)
    }
    prev_v = cur_v
    prev_d = cur_d
    prev_in = cur_in
  }

  let m = clipped_v.length()
  if m < 3 {
    return []
  }

  // Stitch smooth limb-circle arcs between consecutive exit/entry horizon vertices
  let out : Array[@types.Coord2D] = []
  for i = 0; i < m; i = i + 1 {
    let a = clipped_v[i]
    let b = clipped_v[(i + 1) % m]
    out.push(@types.vec3_to_lonlat(a))
    if clipped_limb[i] && clipped_limb[(i + 1) % m] {
      let th1 = @math.atan2(a.z, a.y)
      let th2 = @math.atan2(b.z, b.y)
      let d_th = @types.wrap_lon_rad(th2 - th1)
      let steps = (d_th.abs() / 0.06).floor().to_int()
      for s = 1; s <= steps; s = s + 1 {
        let th = th1 + d_th * s.to_double() / (steps + 1).to_double()
        let lv = @types.Vec3::new(
          min_cos_c,
          r_limb * @math.cos(th),
          r_limb * @math.sin(th),
        )
        out.push(@types.vec3_to_lonlat(lv))
      }
    }
  }
  [close_ring(out)]
}

///|
/// Clip an open geographic polyline against a spherical small circle (`clip_angle_deg`)
/// in rotated coordinates (`rot`), splitting cleanly at horizon crossings.
pub fn clip_polyline_circle(
  line : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  clip_angle_deg : Double,
) -> Array[Array[@types.Coord2D]] {
  let n = line.length()
  if n < 2 {
    return []
  }
  let min_cos_c = @math.cos(
    @types.deg_to_rad(@types.clamp(clip_angle_deg, 5.0, 179.0)),
  )
  let segs : Array[Array[@types.Coord2D]] = []
  let mut cur_seg : Array[@types.Coord2D] = []

  let mut prev_v = rot.forward_vec3(@types.lonlat_to_vec3(line[0].x, line[0].y))
  let mut prev_d = prev_v.x - min_cos_c
  let mut prev_in = prev_d >= 0.0
  if prev_in {
    cur_seg.push(@types.vec3_to_lonlat(prev_v))
  }

  for i = 1; i < n; i = i + 1 {
    let cur_v = rot.forward_vec3(@types.lonlat_to_vec3(line[i].x, line[i].y))
    let cur_d = cur_v.x - min_cos_c
    let cur_in = cur_d >= 0.0
    if cur_in != prev_in {
      let denom = prev_d - cur_d
      let t = if denom.abs() > 1.0e-15 { prev_d / denom } else { 0.5 }
      let iv = @types.Vec3::new(
        prev_v.x + t * (cur_v.x - prev_v.x),
        prev_v.y + t * (cur_v.y - prev_v.y),
        prev_v.z + t * (cur_v.z - prev_v.z),
      ).normalize()
      let pt = @types.vec3_to_lonlat(iv)
      if prev_in {
        cur_seg.push(pt)
        if cur_seg.length() >= 2 {
          segs.push(cur_seg)
        }
        cur_seg = []
      } else {
        cur_seg = [pt]
      }
    }
    if cur_in {
      cur_seg.push(@types.vec3_to_lonlat(cur_v))
    }
    prev_v = cur_v
    prev_d = cur_d
    prev_in = cur_in
  }
  if cur_seg.length() >= 2 {
    segs.push(cur_seg)
  }
  segs
}

///|
/// Sutherland-Hodgman half-plane clip along `x <= bound` (if `keep_less`) or `x >= bound`.
fn clip_poly_x(
  pts : Array[@types.Coord2D],
  bound : Double,
  keep_less : Bool,
) -> Array[@types.Coord2D] {
  let n = pts.length()
  if n == 0 {
    return []
  }
  let out : Array[@types.Coord2D] = []
  let mut prev = pts[n - 1]
  let mut prev_in = if keep_less { prev.x <= bound } else { prev.x >= bound }
  for i = 0; i < n; i = i + 1 {
    let cur = pts[i]
    let cur_in = if keep_less { cur.x <= bound } else { cur.x >= bound }
    if cur_in != prev_in {
      let dx = cur.x - prev.x
      let t = if dx.abs() > 1.0e-12 { (bound - prev.x) / dx } else { 0.5 }
      out.push(@types.Coord2D::new(bound, prev.y + t * (cur.y - prev.y)))
    }
    if cur_in {
      out.push(cur)
    }
    prev = cur
    prev_in = cur_in
  }
  out
}

///|
/// Sutherland-Hodgman half-plane clip along `y <= bound` (if `keep_less`) or `y >= bound`.
fn clip_poly_y(
  pts : Array[@types.Coord2D],
  bound : Double,
  keep_less : Bool,
) -> Array[@types.Coord2D] {
  let n = pts.length()
  if n == 0 {
    return []
  }
  let out : Array[@types.Coord2D] = []
  let mut prev = pts[n - 1]
  let mut prev_in = if keep_less { prev.y <= bound } else { prev.y >= bound }
  for i = 0; i < n; i = i + 1 {
    let cur = pts[i]
    let cur_in = if keep_less { cur.y <= bound } else { cur.y >= bound }
    if cur_in != prev_in {
      let dy = cur.y - prev.y
      let t = if dy.abs() > 1.0e-12 { (bound - prev.y) / dy } else { 0.5 }
      out.push(@types.Coord2D::new(prev.x + t * (cur.x - prev.x), bound))
    }
    if cur_in {
      out.push(cur)
    }
    prev = cur
    prev_in = cur_in
  }
  out
}

///|
/// Clip a closed 2D polygon against an axis-aligned rectangular bounding box `[min_x, min_y, max_x, max_y]`.
pub fn clip_polygon_extent(
  ring : Array[@types.Coord2D],
  box : @types.BBox,
) -> Array[@types.Coord2D] {
  let mut pts = strip_closing_vertex(ring)
  if pts.length() < 3 {
    return []
  }
  pts = clip_poly_x(pts, box.min_x, false)
  pts = clip_poly_x(pts, box.max_x, true)
  pts = clip_poly_y(pts, box.min_y, false)
  pts = clip_poly_y(pts, box.max_y, true)
  if pts.length() < 3 {
    []
  } else {
    close_ring(pts)
  }
}

///|
/// Clip an open 2D polyline against an axis-aligned rectangular bounding box using Liang-Barsky.
pub fn clip_polyline_extent(
  line : Array[@types.Coord2D],
  box : @types.BBox,
) -> Array[Array[@types.Coord2D]] {
  let segs : Array[Array[@types.Coord2D]] = []
  let mut cur : Array[@types.Coord2D] = []
  for i = 0; i + 1 < line.length(); i = i + 1 {
    let a = line[i]
    let b = line[i + 1]
    let dx = b.x - a.x
    let dy = b.y - a.y
    let p = [-dx, dx, -dy, dy]
    let q = [a.x - box.min_x, box.max_x - a.x, a.y - box.min_y, box.max_y - a.y]
    let mut t0 = 0.0
    let mut t1 = 1.0
    let mut accept = true
    for k = 0; k < 4; k = k + 1 {
      if p[k].abs() < 1.0e-15 {
        if q[k] < 0.0 {
          accept = false
          break
        }
      } else {
        let r = q[k] / p[k]
        if p[k] < 0.0 {
          if r > t1 {
            accept = false
            break
          }
          if r > t0 {
            t0 = r
          }
        } else {
          if r < t0 {
            accept = false
            break
          }
          if r < t1 {
            t1 = r
          }
        }
      }
    }
    if accept {
      let pa = @types.Coord2D::new(a.x + t0 * dx, a.y + t0 * dy)
      let pb = @types.Coord2D::new(a.x + t1 * dx, a.y + t1 * dy)
      if cur.length() == 0 {
        cur.push(pa)
      } else {
        let prev_end = cur[cur.length() - 1]
        if (prev_end.x - pa.x).abs() > 1.0e-9 ||
          (prev_end.y - pa.y).abs() > 1.0e-9 {
          if cur.length() >= 2 {
            segs.push(cur)
          }
          cur = [pa]
        }
      }
      cur.push(pb)
      if t1 < 1.0 - 1.0e-12 {
        if cur.length() >= 2 {
          segs.push(cur)
        }
        cur = []
      }
    } else if cur.length() >= 2 {
      segs.push(cur)
      cur = []
    } else {
      cur = []
    }
  }
  if cur.length() >= 2 {
    segs.push(cur)
  }
  segs
}

///|
/// Detect whether a geographic ring wraps around the South Pole (Antarctica polar cap).
fn is_south_polar_cap(clean : Array[@types.Coord2D]) -> Bool {
  let mut has_sp = false
  let mut max_lat = -90.0
  for i = 0; i < clean.length(); i = i + 1 {
    if clean[i].y <= -89.4 {
      has_sp = true
    }
    if clean[i].y > max_lat {
      max_lat = clean[i].y
    }
  }
  has_sp && max_lat < -55.0
}

///|
/// Clip a closed geographic polygon ring cleanly against the antimeridian (±180°) and latitude/longitude
/// strip bounds after applying `rot` (3-axis spherical rotation).
/// Properly splits polygons crossing ±180° into clean seam-closed sub-polygons and closes South Polar caps
/// (Antarctica) along `min_lat` without horizontal wrap-around streaks.
pub fn clip_polygon_antimeridian(
  ring : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  min_lat~ : Double = -89.4,
  max_lat~ : Double = 89.4,
  limit_dlon~ : Double = 179.92,
) -> Array[Array[@types.Coord2D]] {
  let clean = strip_closing_vertex(ring)
  let n = clean.length()
  if n < 3 {
    return []
  }

  // Handle pure-yaw Antarctica polar cap directly so the south skirt never tears
  if rot.sin_phi.abs() < 1.0e-10 &&
    rot.sin_gamma.abs() < 1.0e-10 &&
    is_south_polar_cap(clean) {
    let coast : Array[@types.Coord2D] = []
    for i = 0; i < n; i = i + 1 {
      if clean[i].y > -89.4 {
        coast.push(rot.forward(clean[i].x, clean[i].y))
      }
    }
    if coast.length() < 3 {
      return []
    }
    // Sort coastline segments starting right after the antimeridian seam crossing
    let mut start_idx = 0
    for i = 0; i < coast.length(); i = i + 1 {
      let a = coast[i].x
      let b = coast[(i + 1) % coast.length()].x
      if (b - a).abs() > 180.0 {
        start_idx = (i + 1) % coast.length()
        break
      }
    }
    let ordered : Array[@types.Coord2D] = []
    for k = 0; k < coast.length(); k = k + 1 {
      let p = coast[(start_idx + k) % coast.length()]
      ordered.push(@types.Coord2D::new(p.x, p.y.max(min_lat)))
    }
    let first_x = ordered[0].x
    let last_x = ordered[ordered.length() - 1].x
    let skirt_steps = 16
    let poly : Array[@types.Coord2D] = []
    for i = 0; i < ordered.length(); i = i + 1 {
      poly.push(ordered[i])
    }
    for s = 0; s <= skirt_steps; s = s + 1 {
      let frac = s.to_double() / skirt_steps.to_double()
      let sx = last_x + (first_x - last_x) * frac
      poly.push(@types.Coord2D::new(sx, min_lat))
    }
    let box = @types.BBox::new(-limit_dlon, min_lat, limit_dlon, max_lat)
    let clipped = clip_polygon_extent(poly, box)
    return if clipped.length() >= 3 { [clipped] } else { [] }
  }

  // Rotate all vertices into rotated geographic space and unwrap longitude continuously
  let rot_pts : Array[@types.Coord2D] = []
  for i = 0; i < n; i = i + 1 {
    rot_pts.push(rot.forward(clean[i].x, clean[i].y))
  }
  let unwrapped : Array[@types.Coord2D] = []
  let mut cur_x = rot_pts[0].x
  let mut min_x = cur_x
  let mut max_x = cur_x
  unwrapped.push(@types.Coord2D::new(cur_x, rot_pts[0].y))
  for i = 1; i < n; i = i + 1 {
    let prev_x = rot_pts[i - 1].x
    let next_x = rot_pts[i].x
    let step = @types.wrap_lon_deg(next_x - prev_x)
    cur_x = cur_x + step
    if cur_x < min_x {
      min_x = cur_x
    }
    if cur_x > max_x {
      max_x = cur_x
    }
    unwrapped.push(@types.Coord2D::new(cur_x, rot_pts[i].y))
  }

  // Test shifts {-360, 0, +360} so polygons straddling ±180° split into clean left & right pieces
  let box = @types.BBox::new(-limit_dlon, min_lat, limit_dlon, max_lat)
  let pieces : Array[Array[@types.Coord2D]] = []
  let shifts = [-360.0, 0.0, 360.0]
  for s = 0; s < shifts.length(); s = s + 1 {
    let sh = shifts[s]
    if max_x + sh < -limit_dlon || min_x + sh > limit_dlon {
      continue
    }
    let shifted : Array[@types.Coord2D] = []
    for i = 0; i < unwrapped.length(); i = i + 1 {
      shifted.push(@types.Coord2D::new(unwrapped[i].x + sh, unwrapped[i].y))
    }
    let c = clip_polygon_extent(shifted, box)
    if c.length() >= 3 {
      pieces.push(c)
    }
  }
  pieces
}

///|
/// Clip an open geographic polyline against the antimeridian (±180°) and latitude/longitude
/// strip bounds after applying `rot`, cleanly splitting across seam jumps.
pub fn clip_polyline_antimeridian(
  line : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  min_lat~ : Double = -89.4,
  max_lat~ : Double = 89.4,
  limit_dlon~ : Double = 179.92,
) -> Array[Array[@types.Coord2D]] {
  if line.length() < 2 {
    return []
  }
  let box = @types.BBox::new(-limit_dlon, min_lat, limit_dlon, max_lat)
  let raw_segs : Array[Array[@types.Coord2D]] = []
  let mut cur : Array[@types.Coord2D] = []
  for i = 0; i < line.length(); i = i + 1 {
    let p = rot.forward(line[i].x, line[i].y)
    if cur.length() > 0 {
      let prev = cur[cur.length() - 1]
      if (p.x - prev.x).abs() > 170.0 {
        if cur.length() >= 2 {
          raw_segs.push(cur)
        }
        cur = []
      }
    }
    cur.push(p)
  }
  if cur.length() >= 2 {
    raw_segs.push(cur)
  }
  let out : Array[Array[@types.Coord2D]] = []
  for i = 0; i < raw_segs.length(); i = i + 1 {
    let clipped = clip_polyline_extent(raw_segs[i], box)
    for j = 0; j < clipped.length(); j = j + 1 {
      out.push(clipped[j])
    }
  }
  out
}

///|
/// Clip a geographic polygon into a single interrupted map lobe `[lon_min, lon_max] × [lat_min, lat_max]`
/// (used by Interrupted Goode Homolosine's 6 lobes: 2 northern + 4 southern lobes).
pub fn clip_polygon_lobe(
  ring : Array[@types.Coord2D],
  rot : @rotation.Rotation3D,
  lon_min : Double,
  lon_max : Double,
  lat_min : Double,
  lat_max : Double,
) -> Array[Array[@types.Coord2D]] {
  let base_pieces = clip_polygon_antimeridian(
    ring,
    rot,
    min_lat=lat_min,
    max_lat=lat_max,
    limit_dlon=179.92,
  )
  let lobe_box = @types.BBox::new(lon_min, lat_min, lon_max, lat_max)
  let out : Array[Array[@types.Coord2D]] = []
  for i = 0; i < base_pieces.length(); i = i + 1 {
    let c = clip_polygon_extent(base_pieces[i], lobe_box)
    if c.length() >= 3 {
      out.push(c)
    }
  }
  out
}
