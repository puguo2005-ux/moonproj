///|
test "Rotation3D centers arbitrary oblique point at (0, 0) and inverts accurately" {
  let rot = @rotation.Rotation3D::from_center(
    116.3974,
    center_lat=39.9093,
    roll_gamma=23.5,
  )
  let c = rot.forward(116.3974, 39.9093)
  assert_true(c.x.abs() < 1.0e-11)
  assert_true(c.y.abs() < 1.0e-11)

  let pts = [
    (0.0, 0.0),
    (116.3974, 39.9093),
    (-73.9857, 40.7484),
    (151.2093, -33.8688),
    (-179.5, 65.0),
    (179.5, -75.0),
  ]
  for i = 0; i < pts.length(); i = i + 1 {
    let (lon, lat) = pts[i]
    let f = rot.forward(lon, lat)
    let b = rot.inverse(f.x, f.y)
    assert_true(@types.wrap_lon_deg(b.x - lon).abs() < 1.0e-9)
    assert_true((b.y - lat).abs() < 1.0e-9)

    // Vec3 path must agree with spherical path
    let v = @types.lonlat_to_vec3(lon, lat)
    let vf = rot.forward_vec3(v)
    let ll = @types.vec3_to_lonlat(vf)
    assert_true(@types.wrap_lon_deg(ll.x - f.x).abs() < 1.0e-9)
    assert_true((ll.y - f.y).abs() < 1.0e-9)
    let vb = rot.inverse_vec3(vf)
    assert_true((vb.x - v.x).abs() < 1.0e-11)
    assert_true((vb.y - v.y).abs() < 1.0e-11)
    assert_true((vb.z - v.z).abs() < 1.0e-11)
  }
}

///|
test "Rotation3D north pole centering turns meridian into equator" {
  let rot = @rotation.Rotation3D::from_center(0.0, center_lat=90.0)
  let np = rot.forward(0.0, 90.0)
  assert_true(np.x.abs() < 1.0e-10)
  assert_true(np.y.abs() < 1.0e-10)
  let eq = rot.forward(0.0, 0.0)
  assert_true((eq.y + 90.0).abs() < 1.0e-10)
}

///|
test "Rotation3D preserves unit norm and exact orthogonality across 8 3-axis orientations" {
  let configs = [
    (0.0, 0.0, 0.0),
    (105.0, 35.0, 0.0),
    (-74.0, 40.7, 25.0),
    (180.0, -45.0, -60.0),
    (-179.5, 70.0, 135.0),
    (45.0, -80.0, -170.0),
    (120.0, 0.0, 90.0),
    (-30.0, 55.0, -45.0),
  ]
  for i = 0; i < configs.length(); i = i + 1 {
    let (lo, la, ga) = configs[i]
    let rot = @rotation.Rotation3D::from_center(
      lo,
      center_lat=la,
      roll_gamma=ga,
    )
    let v = @types.lonlat_to_vec3(116.4, 39.9)
    let rv = rot.forward_vec3(v)
    assert_true((rv.norm() - 1.0).abs() < 1.0e-12)
    let bv = rot.inverse_vec3(rv)
    assert_true((bv.x - v.x).abs() < 1.0e-11)
    assert_true((bv.y - v.y).abs() < 1.0e-11)
    assert_true((bv.z - v.z).abs() < 1.0e-11)
  }
}
