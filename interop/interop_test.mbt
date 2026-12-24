///|
test "mooncrs integration transforms EPSG:4326 <-> EPSG:3857 and produces accuracy report" {
  let r = @interop.mooncrs_transform_with_report(
    "EPSG:4326", "EPSG:3857", 116.3974, 39.9093,
  )
  assert_true((r.x - 12957300.0).abs() < 2000.0)
  assert_true((r.y - 4852800.0).abs() < 2000.0)
  assert_true(r.report_text.length() > 20)
}

///|
test "engineering CRS to cartographic thematic projection pipeline works end-to-end" {
  let (geo, proj, report) = @interop.engineering_to_cartographic(
    "EPSG:3857",
    12957300.0,
    4852800.0,
    @types.ProjParams::new("wintri", lon_0=105.0),
  )
  assert_true((geo.x - 116.4).abs() < 0.05)
  assert_true((geo.y - 39.9).abs() < 0.05)
  assert_true(proj.x.abs() > 100000.0)
  assert_true(report.report_text.length() > 10)
}

///|
test "moongeodesy integration computes Beijing->New York geodesic vs rhumb and China GCJ-02 roundtrip" {
  let route = @interop.geodesic_route_analysis(
    116.4,
    39.9,
    -74.0,
    40.7,
    steps=32,
  )
  assert_true(route.geodesic_km > 10900.0 && route.geodesic_km < 11100.0)
  assert_true(route.rhumb_km > route.geodesic_km)
  assert_true(route.saved_km > 2000.0)
  assert_eq(route.geodesic_points.length(), 33)

  let ring = @interop.geodesic_circle(116.4, 39.9, 500.0, steps=36)
  assert_eq(ring.length(), 37)
  let area = @interop.geodesic_polygon_area(ring)
  assert_true(area.area_km2 > 750000.0 && area.area_km2 < 810000.0)

  let gcj = @interop.china_convert("wgs84_to_gcj02", 116.3974, 39.9093)
  let back = @interop.china_convert("gcj02_to_wgs84", gcj.x, gcj.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-5)
  assert_true((back.y - 39.9093).abs() < 1.0e-5)
}

///|
test "interop rejects invalid CRS definitions cleanly and supports CGCS2000 & UTM" {
  let bad : Result[@interop.CrsReportResult, @types.ProjError] = Ok(
    @interop.mooncrs_transform_with_report(
      "EPSG:9999999", "EPSG:4326", 0.0, 0.0,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(bad is Err(_))

  let utm = @interop.mooncrs_transform_with_report(
    "EPSG:4326", "EPSG:32650", 116.3974, 39.9093,
  )
  assert_true((utm.x - 448494.0).abs() < 200.0)
  assert_true((utm.y - 4417865.0).abs() < 200.0)
}
