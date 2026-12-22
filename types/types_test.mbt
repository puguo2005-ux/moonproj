///|
fn approx_eq(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() <= tol
}

///|
test "wgs84 ellipsoid parameters" {
  let e = @types.Ellipsoid::wgs84()
  assert_eq(e.a, 6378137.0)
  assert_true(approx_eq(e.b, 6356752.314245179, 1.0e-9))
  assert_true(approx_eq(e.e2, 0.0066943799901413165, 1.0e-15))
  assert_true(approx_eq(e.ep2, 0.006739496742276434, 1.0e-15))
}

///|
test "cgcs2000 matches grs80 geometry" {
  let c = @types.Ellipsoid::cgcs2000()
  let g = @types.Ellipsoid::grs80()
  assert_eq(c.a, g.a)
  assert_eq(c.rf, g.rf)
  assert_true(approx_eq(c.b, g.b, 1.0e-12))
}

///|
test "from_a_rf validation" {
  let sphere = @types.Ellipsoid::from_a_rf("WebSphere", 6378137.0, 0.0)
  assert_eq(sphere.b, 6378137.0)
  assert_eq(sphere.e2, 0.0)
  let invalid = try {
    let _ = @types.Ellipsoid::from_a_rf("Bad", -1.0, 298.0)
    false
  } catch {
    @types.ProjError::InvalidParameter(_) => true
    _ => false
  }
  assert_true(invalid)
}

///|
test "degree and radian conversions" {
  assert_true(approx_eq(@types.deg_to_rad(180.0), @types.PI, 1.0e-15))
  assert_true(approx_eq(@types.rad_to_deg(@types.HALF_PI), 90.0, 1.0e-15))
}
