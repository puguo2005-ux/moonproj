///|
test "spherical signed excess area matches exact analytical octant (pi/2 sr) & normalizes inverted winding" {
  // Spherical octant: (0,0) -> (90,0) -> (0,90) has exact solid angle pi/2 steradians!
  let octant_ccw = [
    @types.Coord2D::new(0.0, 0.0),
    @types.Coord2D::new(90.0, 0.0),
    @types.Coord2D::new(0.0, 90.0),
    @types.Coord2D::new(0.0, 0.0),
  ]
  let area_ccw = @clip.spherical_ring_area_sr(octant_ccw)
  assert_true((area_ccw - @types.HALF_PI).abs() < 1.0e-12)
  assert_true(@clip.is_ring_ccw_spherical(octant_ccw))

  let octant_cw = @clip.reverse_ring(octant_ccw)
  let area_cw = @clip.spherical_ring_area_sr(octant_cw)
  assert_true((area_cw + @types.HALF_PI).abs() < 1.0e-12)
  assert_true(!@clip.is_ring_ccw_spherical(octant_cw))

  // Deliberately pass inverted CW outer + CCW hole and verify normalize fixes both
  let hole_ccw = [
    @types.Coord2D::new(20.0, 15.0),
    @types.Coord2D::new(40.0, 15.0),
    @types.Coord2D::new(40.0, 35.0),
    @types.Coord2D::new(20.0, 35.0),
    @types.Coord2D::new(20.0, 15.0),
  ]
  let bad = @clip.SphericalPolygon::new(octant_cw, holes=[hole_ccw])
  let norm = @clip.normalize_spherical_polygon(bad)
  assert_true(@clip.is_ring_ccw_spherical(norm.outer))
  assert_eq(norm.holes.length(), 1)
  assert_true(!@clip.is_ring_ccw_spherical(norm.holes[0]))
}

///|
test "holed spherical small-circle horizon clipping preserves Lesotho hole inside South Africa" {
  let sa = @clip.SphericalPolygon::new(
    [
      @types.Coord2D::new(17.0, -34.0),
      @types.Coord2D::new(32.5, -34.0),
      @types.Coord2D::new(32.5, -22.0),
      @types.Coord2D::new(17.0, -22.0),
      @types.Coord2D::new(17.0, -34.0),
    ],
    holes=[
      [
        @types.Coord2D::new(27.0, -30.5),
        @types.Coord2D::new(27.0, -28.6),
        @types.Coord2D::new(29.4, -28.6),
        @types.Coord2D::new(29.4, -30.5),
        @types.Coord2D::new(27.0, -30.5),
      ],
    ],
  )
  // Front-facing view centered over Southern Africa: preserves outer + 1 hole
  let rot_front = @rotation.Rotation3D::from_center(25.0, center_lat=-29.0)
  let pieces = @clip.clip_spherical_polygon_circle(sa, rot_front, 89.0)
  assert_eq(pieces.length(), 1)
  assert_eq(pieces[0].holes.length(), 1)
  assert_true(pieces[0].outer.length() >= 4)
  assert_true(pieces[0].holes[0].length() >= 4)

  // Antipodal view: completely behind horizon -> 0 pieces
  let rot_back = @rotation.Rotation3D::from_center(-155.0, center_lat=29.0)
  let hidden = @clip.clip_spherical_polygon_circle(sa, rot_back, 89.0)
  assert_eq(hidden.length(), 0)
}

///|
test "holed spherical antimeridian clipping splits polygon across +-180 and assigns hole cleanly" {
  // Large Pacific box crossing ±180° (170°E .. -170°W) with an interior hole on the East side (173..177°E)
  let pac = @clip.SphericalPolygon::new(
    [
      @types.Coord2D::new(170.0, -20.0),
      @types.Coord2D::new(-170.0, -20.0),
      @types.Coord2D::new(-170.0, -10.0),
      @types.Coord2D::new(170.0, -10.0),
      @types.Coord2D::new(170.0, -20.0),
    ],
    holes=[
      [
        @types.Coord2D::new(173.0, -17.0),
        @types.Coord2D::new(173.0, -13.0),
        @types.Coord2D::new(177.0, -13.0),
        @types.Coord2D::new(177.0, -17.0),
        @types.Coord2D::new(173.0, -17.0),
      ],
    ],
  )
  let pieces = @clip.clip_spherical_polygon_antimeridian(
    pac,
    @rotation.Rotation3D::identity(),
  )
  assert_true(pieces.length() >= 2)
  let mut total_holes = 0
  for i = 0; i < pieces.length(); i = i + 1 {
    total_holes = total_holes + pieces[i].holes.length()
  }
  assert_eq(total_holes, 1)
}
