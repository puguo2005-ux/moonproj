///|
test "UTM 50N Beijing Tiananmen forward and inverse accuracy" {
  let params = @parser.parse_proj("+proj=utm +zone=50 +datum=WGS84 +units=m")
  let proj = @projections.Projection::from_params(params)

  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true((p.x - 448494.083908).abs() < 1.0e-4)
  assert_true((p.y - 4417864.260680).abs() < 1.0e-4)

  let back = proj.inverse_deg(p.x, p.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-10)
  assert_true((back.y - 39.9093).abs() < 1.0e-10)
}

///|
test "CGCS2000 3-degree Gauss-Kruger zone 39 (EPSG:4527) accuracy" {
  let params = @parser.parse_proj(
    "+proj=tmerc +lat_0=0 +lon_0=117 +k=1 +x_0=39500000 +y_0=0 +ellps=GRS80 +units=m",
  )
  let proj = @projections.Projection::from_params(params)

  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true((p.x - 39448473.473297).abs() < 1.0e-4)
  assert_true((p.y - 4419632.113411).abs() < 1.0e-4)

  let back = proj.inverse_deg(p.x, p.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-10)
  assert_true((back.y - 39.9093).abs() < 1.0e-10)
}

///|
test "UTM 56S Southern Hemisphere Sydney accuracy" {
  let params = @parser.parse_proj(
    "+proj=utm +zone=56 +south +datum=WGS84 +units=m",
  )
  let proj = @projections.Projection::from_params(params)

  let p = proj.forward_deg(151.2093, -33.8688)
  assert_true((p.x - 334368.633648).abs() < 1.0e-4)
  assert_true((p.y - 6250948.345385).abs() < 1.0e-4)

  let back = proj.inverse_deg(p.x, p.y)
  assert_true((back.x - 151.2093).abs() < 1.0e-10)
  assert_true((back.y - -33.8688).abs() < 1.0e-10)
}

///|
test "tmerc with non-zero lat_0 (British National Grid style) and extreme longitude" {
  let bng = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=tmerc +lat_0=49 +lon_0=-2 +k=0.9996012717 +x_0=400000 +y_0=-100000 +datum=OSGB36 +units=m",
    ),
  )
  let london = bng.forward_deg(-0.1276, 51.5074)
  let london_back = bng.inverse_deg(london.x, london.y)
  assert_true((london_back.x - -0.1276).abs() < 1.0e-10)
  assert_true((london_back.y - 51.5074).abs() < 1.0e-10)

  // Karney (2011) wide-zone test: 45 deg off CM (< 1e-11 deg) and 75 deg off CM (< 1e-5 deg)
  let far_tm = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=tmerc +lat_0=0 +lon_0=0 +k=0.9996 +x_0=0 +y_0=0 +datum=WGS84 +units=m",
    ),
  )
  let p45 = far_tm.forward_deg(45.0, 20.0)
  let p45_back = far_tm.inverse_deg(p45.x, p45.y)
  assert_true((p45_back.x - 45.0).abs() < 1.0e-11)
  assert_true((p45_back.y - 20.0).abs() < 1.0e-11)

  let far = far_tm.forward_deg(75.0, 0.0)
  assert_true((far.x - 13068071.826331).abs() < 1.0e-5)
  assert_true(far.y.abs() < 1.0e-9)
  let far_back = far_tm.inverse_deg(far.x, far.y)
  assert_true((far_back.x - 75.0).abs() < 1.0e-5)
  assert_true(far_back.y.abs() < 1.0e-10)
}
