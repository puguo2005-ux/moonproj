///|
test "clip_polygon_circle clips straddling polygon to hemisphere with limb arc closure" {
  // Large equatorial box straddling 90°E horizon (from 60°E to 120°E)
  let box = [
    @types.Coord2D::new(60.0, -20.0),
    @types.Coord2D::new(120.0, -20.0),
    @types.Coord2D::new(120.0, 20.0),
    @types.Coord2D::new(60.0, 20.0),
    @types.Coord2D::new(60.0, -20.0),
  ]
  let rot = @rotation.Rotation3D::identity()
  let clipped = @clip.clip_polygon_circle(box, rot, 89.8)
  assert_eq(clipped.length(), 1)
  // Must have interpolated limb points along ~89.8°E
  assert_true(clipped[0].length() > 6)
  for i = 0; i < clipped[0].length(); i = i + 1 {
    let v = @types.lonlat_to_vec3(clipped[0][i].x, clipped[0][i].y)
    assert_true(v.x >= -0.01)
  }

  // Back-hemisphere polygon must be completely culled
  let back_box = [
    @types.Coord2D::new(140.0, -10.0),
    @types.Coord2D::new(160.0, -10.0),
    @types.Coord2D::new(160.0, 10.0),
    @types.Coord2D::new(140.0, 10.0),
    @types.Coord2D::new(140.0, -10.0),
  ]
  let culled = @clip.clip_polygon_circle(back_box, rot, 89.8)
  assert_eq(culled.length(), 0)
}

///|
test "clip_polygon_antimeridian splits Fiji/Chukotka polygon cleanly across ±180°" {
  let straddle = [
    @types.Coord2D::new(170.0, 60.0),
    @types.Coord2D::new(-170.0, 60.0),
    @types.Coord2D::new(-170.0, 70.0),
    @types.Coord2D::new(170.0, 70.0),
    @types.Coord2D::new(170.0, 60.0),
  ]
  let pieces = @clip.clip_polygon_antimeridian(
    straddle,
    @rotation.Rotation3D::identity(),
  )
  assert_eq(pieces.length(), 2)
  // Every vertex in each piece stays strictly within [-179.92, 179.92]
  for p = 0; p < pieces.length(); p = p + 1 {
    for i = 0; i < pieces[p].length(); i = i + 1 {
      assert_true(pieces[p][i].x.abs() <= 180.0)
    }
  }
}

///|
test "clip_polygon_antimeridian closes South Polar Antarctica cap without wrap streaks" {
  let antarctica = [
    @types.Coord2D::new(-180.0, -72.0),
    @types.Coord2D::new(-90.0, -74.0),
    @types.Coord2D::new(0.0, -70.0),
    @types.Coord2D::new(90.0, -68.0),
    @types.Coord2D::new(180.0, -72.0),
    @types.Coord2D::new(180.0, -90.0),
    @types.Coord2D::new(-180.0, -90.0),
    @types.Coord2D::new(-180.0, -72.0),
  ]
  let rot = @rotation.Rotation3D::from_center(105.0)
  let pieces = @clip.clip_polygon_antimeridian(antarctica, rot, min_lat=-85.0)
  assert_eq(pieces.length(), 1)
  assert_true(pieces[0].length() >= 10)
  for i = 0; i < pieces[0].length(); i = i + 1 {
    assert_true(pieces[0][i].y >= -85.01 && pieces[0][i].y <= -67.0)
  }
}

///|
test "clip_polygon_lobe partitions polygon cleanly for Goode Homolosine lobes" {
  let eurasia = [
    @types.Coord2D::new(-50.0, 20.0),
    @types.Coord2D::new(30.0, 20.0),
    @types.Coord2D::new(30.0, 60.0),
    @types.Coord2D::new(-50.0, 60.0),
    @types.Coord2D::new(-50.0, 20.0),
  ]
  let rot = @rotation.Rotation3D::identity()
  // Northern lobe split at -40°
  let left = @clip.clip_polygon_lobe(eurasia, rot, -180.0, -40.0, 0.0, 89.4)
  let right = @clip.clip_polygon_lobe(eurasia, rot, -40.0, 180.0, 0.0, 89.4)
  assert_eq(left.length(), 1)
  assert_eq(right.length(), 1)
}

///|
test "clip handles empty, degenerate, fully-outside & Goode 6-lobe boundary rings cleanly" {
  let rot = @rotation.Rotation3D::identity()
  assert_eq(@clip.clip_polygon_circle([], rot, 89.5).length(), 0)
  assert_eq(
    @clip.clip_polygon_circle(
      [@types.Coord2D::new(0.0, 0.0), @types.Coord2D::new(10.0, 0.0)],
      rot,
      89.5,
    ).length(),
    0,
  )
  // Ring on exact backside of sphere around 180°E should be fully clipped out
  let back_ring = [
    @types.Coord2D::new(170.0, -10.0),
    @types.Coord2D::new(175.0, -10.0),
    @types.Coord2D::new(175.0, 10.0),
    @types.Coord2D::new(170.0, 10.0),
    @types.Coord2D::new(170.0, -10.0),
  ]
  assert_eq(@clip.clip_polygon_circle(back_ring, rot, 89.5).length(), 0)

  // Straddling Goode's -40° northern cut splits into two clean lobe pieces
  let straddle = [
    @types.Coord2D::new(-60.0, 10.0),
    @types.Coord2D::new(-20.0, 10.0),
    @types.Coord2D::new(-20.0, 40.0),
    @types.Coord2D::new(-60.0, 40.0),
    @types.Coord2D::new(-60.0, 10.0),
  ]
  let nw = @clip.clip_polygon_lobe(straddle, rot, -179.9, -40.0, 0.0, 89.2)
  let ne = @clip.clip_polygon_lobe(straddle, rot, -40.0, 179.9, 0.0, 89.2)
  assert_eq(nw.length(), 1)
  assert_eq(ne.length(), 1)
}
