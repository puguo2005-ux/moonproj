///|
test "Observer geodetic <-> ENU <-> NED <-> AER exact round-trip" {
  // Ground station in Beijing (50m altitude) tracking a drone 1.5 km NE at 350m altitude
  let obs = @topocentric.Observer::wgs84(116.3974, 39.9093, 50.0)
  let drone_enu = @topocentric.Enu::{ east: 1000.0, north: 1200.0, up: 300.0, }

  let geo = obs.enu_to_geodetic(drone_enu)
  let back_enu = obs.geodetic_to_enu(geo.x, geo.y, geo.z)
  assert_true((back_enu.east - 1000.0).abs() < 1.0e-7)
  assert_true((back_enu.north - 1200.0).abs() < 1.0e-7)
  assert_true((back_enu.up - 300.0).abs() < 1.0e-7)

  // NED check
  let ned = obs.geodetic_to_ned(geo.x, geo.y, geo.z)
  assert_true((ned.north - 1200.0).abs() < 1.0e-7)
  assert_true((ned.east - 1000.0).abs() < 1.0e-7)
  assert_true((ned.down - -300.0).abs() < 1.0e-7)
  let geo_from_ned = obs.ned_to_geodetic(ned)
  assert_true((geo_from_ned.x - geo.x).abs() < 1.0e-10)
  assert_true((geo_from_ned.y - geo.y).abs() < 1.0e-10)

  // AER check
  let aer = obs.geodetic_to_aer(geo.x, geo.y, geo.z)
  let expected_range = (1000.0 * 1000.0 + 1200.0 * 1200.0 + 300.0 * 300.0).sqrt()
  assert_true((aer.range_m - expected_range).abs() < 1.0e-6)
  assert_true(aer.azimuth_deg > 39.0 && aer.azimuth_deg < 40.5)
  assert_true(aer.elevation_deg > 10.0 && aer.elevation_deg < 12.0)

  let geo_from_aer = obs.aer_to_geodetic(aer)
  assert_true((geo_from_aer.x - geo.x).abs() < 1.0e-10)
  assert_true((geo_from_aer.y - geo.y).abs() < 1.0e-10)
  assert_true((geo_from_aer.z - geo.z).abs() < 1.0e-6)
}

///|
test "Satellite line-of-sight horizon visibility check" {
  let obs = @topocentric.Observer::wgs84(116.3974, 39.9093, 50.0)
  // LEO satellite overhead at 550 km altitude -> clearly above horizon
  assert_eq(obs.is_above_horizon(118.0, 41.0, 550000.0), true)
  // Ground station in Shanghai (1067 km away at 10m altitude) -> below tangent horizon due to Earth curvature!
  assert_eq(obs.is_above_horizon(121.4737, 31.2304, 10.0), false)
}
