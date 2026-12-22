///|
test "root facade wgs84 ecef round-trip" {
  let ecef = @moonproj.geodetic_to_ecef_wgs84(121.4737, 31.2304, 10.0)
  let back = @moonproj.ecef_to_geodetic_wgs84(ecef)
  assert_true((back.x - 121.4737).abs() < 1.0e-10)
  assert_true((back.y - 31.2304).abs() < 1.0e-10)
  assert_true((back.z - 10.0).abs() < 1.0e-6)
}
