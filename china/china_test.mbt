///|
test "WGS84 <-> GCJ-02 iterative round-trip across Chinese cities" {
  let cities = [
    (116.3974, 39.9093), // Beijing
    (121.4737, 31.2304), // Shanghai
    (113.2644, 23.1291), // Guangzhou
    (104.0668, 30.5728), // Chengdu
    (87.6168, 43.8256), // Urumqi
  ]
  for i = 0; i < cities.length(); i = i + 1 {
    let (lon, lat) = cities[i]
    let gcj = @china.wgs84_to_gcj02(lon, lat)
    // Offset in China is non-zero (~50m to ~700m)
    assert_true((gcj.x - lon).abs() > 1.0e-4 || (gcj.y - lat).abs() > 1.0e-4)
    let back = @china.gcj02_to_wgs84(gcj.x, gcj.y)
    assert_true((back.x - lon).abs() < 1.0e-10)
    assert_true((back.y - lat).abs() < 1.0e-10)
  }
}

///|
test "Beijing Tiananmen WGS84 -> GCJ-02 -> BD-09 expected offset range" {
  let gcj = @china.wgs84_to_gcj02(116.3912757, 39.906217)
  // Known GCJ-02 offset in central Beijing: ~+0.0062 lon, ~+0.0014 lat
  assert_true((gcj.x - 116.3975).abs() < 0.001)
  assert_true((gcj.y - 39.9076).abs() < 0.001)

  let bd = @china.wgs84_to_bd09(116.3912757, 39.906217)
  let back = @china.bd09_to_wgs84(bd.x, bd.y)
  assert_true((back.x - 116.3912757).abs() < 1.0e-10)
  assert_true((back.y - 39.906217).abs() < 1.0e-10)
}

///|
test "out_of_china coordinates remain unchanged in WGS84 <-> GCJ-02" {
  assert_eq(@china.out_of_china(-73.9857, 40.7484), true)
  assert_eq(@china.out_of_china(116.3974, 39.9093), false)

  let nyc = @china.wgs84_to_gcj02(-73.9857, 40.7484)
  assert_eq(nyc.x, -73.9857)
  assert_eq(nyc.y, 40.7484)
}
