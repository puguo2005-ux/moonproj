///|
fn approx_eq(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() <= tol
}

///|
test "geodetic <-> ecef round-trip for Beijing, equator, and poles" {
  let wgs84 = @types.Ellipsoid::wgs84()
  let cases = [
    (116.3974, 39.9093, 50.0),
    (0.0, 0.0, 0.0),
    (-73.9857, 40.7484, 381.0),
    (151.2093, -33.8688, 12.5),
    (0.0, 90.0, 100.0),
    (0.0, -90.0, 2835.0),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (lon, lat, h) = cases[i]
    let ecef = @datum.geodetic_to_ecef_deg(lon, lat, h, wgs84)
    let back = @datum.ecef_to_geodetic_deg(ecef, wgs84)
    assert_true(approx_eq(back.y, lat, 1.0e-10))
    assert_true(approx_eq(back.z, h, 1.0e-6))
    if lat.abs() < 89.9999 {
      assert_true(approx_eq(back.x, lon, 1.0e-10))
    }
  }
}

///|
test "helmert 7-parameter forward and inverse exact round-trip" {
  let wgs84 = @types.Ellipsoid::wgs84()
  let ecef = @datum.geodetic_to_ecef_deg(116.3974, 39.9093, 45.0, wgs84)
  let shift = @types.DatumShift::SevenParam(
    -12.5, 114.2, 41.8, 0.15, -0.23, 0.41, 1.25,
  )
  let shifted = @datum.apply_helmert_to_wgs84(ecef, shift)
  let back = @datum.apply_helmert_from_wgs84(shifted, shift)
  assert_true(approx_eq(back.x, ecef.x, 1.0e-8))
  assert_true(approx_eq(back.y, ecef.y, 1.0e-8))
  assert_true(approx_eq(back.z, ecef.z, 1.0e-8))
}

///|
test "datum transform round-trip Beijing54 <-> WGS84" {
  let wgs84 = @types.Datum::wgs84()
  let bj54 = @types.Datum::beijing54(
    @types.DatumShift::SevenParam(15.8, -154.4, -82.3, 0.0, 0.0, 0.0, 0.0),
  )
  let to_wgs = @datum.transform_datum_deg(116.3974, 39.9093, 50.0, bj54, wgs84)
  let back = @datum.transform_datum_deg(
    to_wgs.x,
    to_wgs.y,
    to_wgs.z,
    wgs84,
    bj54,
  )
  assert_true(approx_eq(back.x, 116.3974, 1.0e-9))
  assert_true(approx_eq(back.y, 39.9093, 1.0e-9))
  assert_true(approx_eq(back.z, 50.0, 1.0e-5))
}
