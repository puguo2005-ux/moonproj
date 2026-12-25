///|
/// Differential verification of 3-axis spherical Euler rotation (`Rotation3D`)
/// directly against `d3-geo@3.1.2::geoRotation([-lon0, -lat0, gamma])`.
test "golden vs d3-geo@3.1.2: Rotation3D matches d3.geoRotation([-105, -35, 20]) to < 1e-9 deg" {
  let rot = @rotation.Rotation3D::from_center(
    105.0,
    center_lat=35.0,
    roll_gamma=20.0,
  )
  let got = rot.forward(116.3974, 39.9093)
  // Oracle output from d3-geo@3.1.2: d3.geoRotation([-105, -35, 20])([116.3974, 39.9093])
  let exp_lon = 6.390569113192574
  let exp_lat = 8.071820264193667
  assert_true((got.x - exp_lon).abs() < 1.0e-9)
  assert_true((got.y - exp_lat).abs() < 1.0e-9)

  // Exact inverse recovery back to Beijing
  let back = rot.inverse(got.x, got.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-9)
  assert_true((back.y - 39.9093).abs() < 1.0e-9)
}
