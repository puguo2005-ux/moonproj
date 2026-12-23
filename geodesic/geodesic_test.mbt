///|
test "WGS84 geodesic inverse & direct round-trip (Beijing -> Shanghai & Beijing -> New York)" {
  // Beijing (116.3974, 39.9093) -> Shanghai (121.4737, 31.2304): ~1067.3 km
  let bj_sh = @geodesic.inverse_wgs84(116.3974, 39.9093, 121.4737, 31.2304)
  assert_true(bj_sh.distance_m > 1066000.0 && bj_sh.distance_m < 1069000.0)
  let dest = @geodesic.direct_wgs84(
    116.3974,
    39.9093,
    bj_sh.azi1_deg,
    bj_sh.distance_m,
  )
  assert_true((dest.lon2_deg - 121.4737).abs() < 1.0e-9)
  assert_true((dest.lat2_deg - 31.2304).abs() < 1.0e-9)

  // Trans-polar long haul: Beijing -> New York (-73.9857, 40.7484): exact WGS84 = 11,010,381.462 m
  let bj_ny = @geodesic.inverse_wgs84(116.3974, 39.9093, -73.9857, 40.7484)
  assert_true((bj_ny.distance_m - 11010381.461695).abs() < 1.0e-3)
  let ny_back = @geodesic.direct_wgs84(
    116.3974,
    39.9093,
    bj_ny.azi1_deg,
    bj_ny.distance_m,
  )
  assert_true((ny_back.lon2_deg - -73.9857).abs() < 1.0e-8)
  assert_true((ny_back.lat2_deg - 40.7484).abs() < 1.0e-8)
}

///|
test "Rhumb line vs Geodesic: Beijing -> NYC geodesic saves > 3,000 km over rhumb" {
  let wgs84 = @types.Ellipsoid::wgs84()
  let geo = @geodesic.inverse(116.3974, 39.9093, -73.9857, 40.7484, wgs84)
  let rhumb = @geodesic.rhumb_inverse(
    116.3974, 39.9093, -73.9857, 40.7484, wgs84,
  )
  // Rhumb line follows ~40N latitude (~14,500+ km), while geodesic arcs over Arctic (~10,990 km)!
  assert_true(rhumb.distance_m - geo.distance_m > 3000000.0)

  let r_dest = @geodesic.rhumb_direct(
    116.3974,
    39.9093,
    rhumb.azi1_deg,
    rhumb.distance_m,
    wgs84,
  )
  assert_true((r_dest.lon2_deg - -73.9857).abs() < 1.0e-8)
  assert_true((r_dest.lat2_deg - 40.7484).abs() < 1.0e-8)
}

///|
test "Geodesic interpolation, geodesic circle, and exact WGS84 octant area" {
  let wgs84 = @types.Ellipsoid::wgs84()
  let path = @geodesic.interpolate_geodesic(
    116.3974, 39.9093, -73.9857, 40.7484, 16, wgs84,
  )
  assert_eq(path.length(), 17)
  // Midpoint of Beijing -> NYC geodesic arcs far north (> 75N near Arctic)
  assert_true(path[8].y > 75.0)

  let circle = @geodesic.geodesic_circle(116.3974, 39.9093, 100000.0, 36, wgs84)
  assert_eq(circle.length(), 37)
  for i = 0; i < circle.length(); i = i + 1 {
    let d = @geodesic.inverse_wgs84(116.3974, 39.9093, circle[i].x, circle[i].y).distance_m
    assert_true((d - 100000.0).abs() < 1.0e-3)
  }

  // Exact WGS84 octant area = 63,758,202.7155 km^2
  let octant = [
    @types.Coord2D::new(0.0, 0.0),
    @types.Coord2D::new(90.0, 0.0),
    @types.Coord2D::new(0.0, 90.0),
  ]
  let area_km2 = @geodesic.polygon_area_m2(octant, wgs84) / 1.0e6
  assert_true((area_km2 - 63758202.715511).abs() < 1.0e-3)

  // 1x1 deg cell at equator = 12,308.776 km^2
  let cell = [
    @types.Coord2D::new(0.0, 0.0),
    @types.Coord2D::new(1.0, 0.0),
    @types.Coord2D::new(1.0, 1.0),
    @types.Coord2D::new(0.0, 1.0),
  ]
  let cell_km2 = @geodesic.polygon_area_m2(cell, wgs84) / 1.0e6
  assert_true((cell_km2 - 12308.776257).abs() < 1.0e-3)
  assert_true(@geodesic.polygon_perimeter_m(cell, wgs84) > 440000.0)
}
