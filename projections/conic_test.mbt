///|
test "China LCC 2SP (lat_1=25, lat_2=47, lon_0=105) accuracy and round-trip" {
  let params = @parser.parse_proj(
    "+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +datum=WGS84 +units=m",
  )
  let proj = @projections.Projection::from_params(params)

  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true((p.x - 956437.506186).abs() < 1.0e-4)
  assert_true((p.y - 4654737.655291).abs() < 1.0e-4)

  let back = proj.inverse_deg(p.x, p.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-10)
  assert_true((back.y - 39.9093).abs() < 1.0e-10)
}

///|
test "LCC 1SP and Southern Hemisphere round-trip" {
  let lcc_1sp = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=lcc +lat_1=35 +lat_0=35 +lon_0=110 +k_0=0.9999 +x_0=500000 +y_0=300000 +datum=WGS84 +units=m",
    ),
  )
  let p = lcc_1sp.forward_deg(118.0, 32.0)
  let back = lcc_1sp.inverse_deg(p.x, p.y)
  assert_true((back.x - 118.0).abs() < 1.0e-10)
  assert_true((back.y - 32.0).abs() < 1.0e-10)

  // Southern hemisphere cone (n < 0)
  let lcc_south = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=lcc +lat_1=-18 +lat_2=-36 +lat_0=-25 +lon_0=135 +datum=WGS84 +units=m",
    ),
  )
  let syd = lcc_south.forward_deg(151.2093, -33.8688)
  let syd_back = lcc_south.inverse_deg(syd.x, syd.y)
  assert_true((syd_back.x - 151.2093).abs() < 1.0e-10)
  assert_true((syd_back.y - -33.8688).abs() < 1.0e-10)
}

///|
test "China Albers and CONUS Albers EPSG:5070 accuracy" {
  let china_aea = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +ellps=GRS80 +units=m",
    ),
  )
  let bj = china_aea.forward_deg(116.3974, 39.9093)
  assert_true((bj.x - 956101.692609).abs() < 1.0e-4)
  assert_true((bj.y - 4344558.285619).abs() < 1.0e-4)
  let bj_back = china_aea.inverse_deg(bj.x, bj.y)
  assert_true((bj_back.x - 116.3974).abs() < 1.0e-10)
  assert_true((bj_back.y - 39.9093).abs() < 1.0e-10)

  // EPSG:5070 NAD83 / Conus Albers (New York City)
  let conus = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=aea +lat_0=23 +lon_0=-96 +lat_1=29.5 +lat_2=45.5 +x_0=0 +y_0=0 +datum=NAD83 +units=m",
    ),
  )
  let nyc = conus.forward_deg(-73.9857, 40.7484)
  assert_true((nyc.x - 1827043.996354).abs() < 1.0e-4)
  assert_true((nyc.y - 2183382.920329).abs() < 1.0e-4)
  let nyc_back = conus.inverse_deg(nyc.x, nyc.y)
  assert_true((nyc_back.x - -73.9857).abs() < 1.0e-10)
  assert_true((nyc_back.y - 40.7484).abs() < 1.0e-10)
}

///|
test "Conic projections reject opposite standard parallels" {
  let bad_lcc = try {
    let _ = @projections.Projection::from_params(
      @parser.parse_proj("+proj=lcc +lat_1=30 +lat_2=-30 +datum=WGS84"),
    )
    false
  } catch {
    @types.ProjError::InvalidParameter(_) => true
    _ => false
  }
  assert_true(bad_lcc)

  let bad_aea = try {
    let _ = @projections.Projection::from_params(
      @parser.parse_proj("+proj=aea +lat_1=30 +lat_2=-30 +datum=WGS84"),
    )
    false
  } catch {
    @types.ProjError::InvalidParameter(_) => true
    _ => false
  }
  assert_true(bad_aea)
}
