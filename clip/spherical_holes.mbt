///|
/// Spherical Polygon-with-Holes Topology Engine (`S^2`):
/// - Exact signed spherical excess area on the unit sphere (Van Oosterom & Strackee / Girard formula)
/// - Automatic winding-order normalization (CCW outer ring, CW interior holes; prevents inverted hemisphere fills)
/// - Holed spherical polygon clipping against small-circle horizons and ±180° antimeridian seams

///|
/// A geographic polygon on the unit sphere consisting of one exterior ring and zero or more interior holes
/// (e.g. South Africa containing Lesotho, Italy containing San Marino, or inland lakes).
#derive(Debug, Eq)
pub(all) struct SphericalPolygon {
  outer : Array[@types.Coord2D]
  holes : Array[Array[@types.Coord2D]]
}

///|
pub fn SphericalPolygon::new(
  outer : Array[@types.Coord2D],
  holes~ : Array[Array[@types.Coord2D]] = [],
) -> SphericalPolygon {
  { outer, holes, }
}

///|
/// Reverse vertex order of a geographic ring while preserving closure if closed.
pub fn reverse_ring(ring : Array[@types.Coord2D]) -> Array[@types.Coord2D] {
  let n = ring.length()
  let out : Array[@types.Coord2D] = []
  for i = n - 1; i >= 0; i = i - 1 {
    out.push(ring[i])
  }
  out
}

///|
/// Compute the exact signed spherical area (in steradians, `[-2π, 2π]`) of a closed
/// geographic ring on the unit sphere using the Van Oosterom–Strackee solid-angle formula
/// anchored at the first vertex.
/// Positive area => counter-clockwise (CCW) exterior ring; negative area => clockwise (CW) hole.
pub fn spherical_ring_area_sr(ring : Array[@types.Coord2D]) -> Double {
  let clean = strip_closing_vertex(ring)
  let n = clean.length()
  if n < 3 {
    return 0.0
  }
  let v0 = @types.lonlat_to_vec3(clean[0].x, clean[0].y)
  let mut total = 0.0
  for i = 1; i + 1 < n; i = i + 1 {
    let v1 = @types.lonlat_to_vec3(clean[i].x, clean[i].y)
    let v2 = @types.lonlat_to_vec3(clean[i + 1].x, clean[i + 1].y)
    // Signed solid angle of spherical triangle (v0, v1, v2):
    // tan(E/2) = det(v0, v1, v2) / (1 + v0·v1 + v1·v2 + v2·v0)
    let num = v0.dot(v1.cross(v2))
    let den = 1.0 + v0.dot(v1) + v1.dot(v2) + v2.dot(v0)
    total = total + 2.0 * @math.atan2(num, den)
  }
  // Wrap to (-2π, 2π]
  let four_pi = 4.0 * @types.PI
  let two_pi = @types.TWO_PI
  let mut a = total % four_pi
  if a > two_pi {
    a = a - four_pi
  } else if a <= -two_pi {
    a = a + four_pi
  }
  a
}

///|
/// Return `true` if the geographic ring is wound counter-clockwise (positive spherical area).
pub fn is_ring_ccw_spherical(ring : Array[@types.Coord2D]) -> Bool {
  spherical_ring_area_sr(ring) >= 0.0
}

///|
/// Normalize a `SphericalPolygon` so the exterior ring is CCW (positive spherical area)
/// and every interior hole is CW (negative spherical area).
pub fn normalize_spherical_polygon(poly : SphericalPolygon) -> SphericalPolygon {
  let outer_norm = if poly.outer.length() >= 3 &&
    !is_ring_ccw_spherical(poly.outer) {
    close_ring(reverse_ring(strip_closing_vertex(poly.outer)))
  } else {
    close_ring(strip_closing_vertex(poly.outer))
  }
  let holes_norm : Array[Array[@types.Coord2D]] = []
  for i = 0; i < poly.holes.length(); i = i + 1 {
    let h = strip_closing_vertex(poly.holes[i])
    if h.length() >= 3 {
      let hn = if is_ring_ccw_spherical(h) {
        close_ring(reverse_ring(h))
      } else {
        close_ring(h)
      }
      holes_norm.push(hn)
    }
  }
  { outer: outer_norm, holes: holes_norm, }
}

///|
/// Standard 2D ray-casting point-in-ring test in rotated `(lon, lat)` degree space
/// (safe after antimeridian splitting where rings lie within `[-180, 180]`).
fn point_in_ring_deg(pt : @types.Coord2D, ring : Array[@types.Coord2D]) -> Bool {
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
    let intersects = (yi > pt.y) != (yj > pt.y) &&
      pt.x < (xj - xi) * (pt.y - yi) / (yj - yi + 1.0e-18) + xi
    if intersects {
      inside = !inside
    }
    j = i
  }
  inside
}

///|
fn ring_centroid_deg(ring : Array[@types.Coord2D]) -> @types.Coord2D {
  let clean = strip_closing_vertex(ring)
  let n = clean.length()
  if n == 0 {
    return @types.Coord2D::new(0.0, 0.0)
  }
  let mut sx = 0.0
  let mut sy = 0.0
  for i = 0; i < n; i = i + 1 {
    sx = sx + clean[i].x
    sy = sy + clean[i].y
  }
  @types.Coord2D::new(sx / n.to_double(), sy / n.to_double())
}

///|
/// Clip a `SphericalPolygon` (outer ring + interior holes) against a spherical small circle
/// of angular radius `clip_angle_deg` in rotated coordinates (`rot`).
pub fn clip_spherical_polygon_circle(
  poly : SphericalPolygon,
  rot : @rotation.Rotation3D,
  clip_angle_deg : Double,
) -> Array[SphericalPolygon] {
  let norm = normalize_spherical_polygon(poly)
  let outer_pieces = clip_polygon_circle(norm.outer, rot, clip_angle_deg)
  if outer_pieces.length() == 0 {
    return []
  }
  let clipped_holes : Array[Array[@types.Coord2D]] = []
  for h = 0; h < norm.holes.length(); h = h + 1 {
    // Clip each hole ring (clip as CCW then restore CW orientation)
    let h_ccw = close_ring(reverse_ring(strip_closing_vertex(norm.holes[h])))
    let h_pieces = clip_polygon_circle(h_ccw, rot, clip_angle_deg)
    for k = 0; k < h_pieces.length(); k = k + 1 {
      let cw = close_ring(reverse_ring(strip_closing_vertex(h_pieces[k])))
      if cw.length() >= 4 {
        clipped_holes.push(cw)
      }
    }
  }
  let result : Array[SphericalPolygon] = []
  for o = 0; o < outer_pieces.length(); o = o + 1 {
    let op = outer_pieces[o]
    let assigned : Array[Array[@types.Coord2D]] = []
    for h = 0; h < clipped_holes.length(); h = h + 1 {
      let c = ring_centroid_deg(clipped_holes[h])
      if outer_pieces.length() == 1 || point_in_ring_deg(c, op) {
        assigned.push(clipped_holes[h])
      }
    }
    result.push({ outer: op, holes: assigned, })
  }
  result
}

///|
/// Clip a `SphericalPolygon` (outer ring + interior holes) across the ±180° antimeridian seam
/// in rotated coordinates (`rot`), assigning clipped hole rings to their containing outer pieces.
pub fn clip_spherical_polygon_antimeridian(
  poly : SphericalPolygon,
  rot : @rotation.Rotation3D,
) -> Array[SphericalPolygon] {
  let norm = normalize_spherical_polygon(poly)
  let outer_pieces = clip_polygon_antimeridian(norm.outer, rot)
  if outer_pieces.length() == 0 {
    return []
  }
  let clipped_holes : Array[Array[@types.Coord2D]] = []
  for h = 0; h < norm.holes.length(); h = h + 1 {
    let h_ccw = close_ring(reverse_ring(strip_closing_vertex(norm.holes[h])))
    let h_pieces = clip_polygon_antimeridian(h_ccw, rot)
    for k = 0; k < h_pieces.length(); k = k + 1 {
      let cw = close_ring(reverse_ring(strip_closing_vertex(h_pieces[k])))
      if cw.length() >= 4 {
        clipped_holes.push(cw)
      }
    }
  }
  let result : Array[SphericalPolygon] = []
  for o = 0; o < outer_pieces.length(); o = o + 1 {
    let op = outer_pieces[o]
    let assigned : Array[Array[@types.Coord2D]] = []
    for h = 0; h < clipped_holes.length(); h = h + 1 {
      let c = ring_centroid_deg(clipped_holes[h])
      if point_in_ring_deg(c, op) {
        assigned.push(clipped_holes[h])
      }
    }
    result.push({ outer: op, holes: assigned, })
  }
  result
}
