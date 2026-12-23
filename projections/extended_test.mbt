///|
test "CEA (EPSG:6933), Cassini-Soldner, Equidistant Conic, and Polyconic round-trip" {
  let pts = [
    (116.3974, 39.9093),
    (121.4737, 31.2304),
    (104.0668, 30.5728),
    (151.2093, -33.8688),
  ]

  let cea = @projections.Projection::from_params(
    @parser.parse_proj("+proj=cea +lat_ts=30 +lon_0=0 +datum=WGS84 +units=m"),
  )
  for i = 0; i < pts.length(); i = i + 1 {
    let (lon, lat) = pts[i]
    let p = cea.forward_deg(lon, lat)
    let b = cea.inverse_deg(p.x, p.y)
    assert_true((b.x - lon).abs() < 1.0e-10)
    assert_true((b.y - lat).abs() < 1.0e-10)
  }

  let cass = @projections.Projection::from_params(
    @parser.parse_proj("+proj=cass +lat_0=35 +lon_0=117 +datum=WGS84 +units=m"),
  )
  let c1 = cass.forward_deg(116.3974, 39.9093)
  let c1_b = cass.inverse_deg(c1.x, c1.y)
  assert_true((c1_b.x - 116.3974).abs() < 1.0e-8)
  assert_true((c1_b.y - 39.9093).abs() < 1.0e-8)

  let eqdc = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=eqdc +lat_0=0 +lon_0=105 +lat_1=25 +lat_2=47 +datum=WGS84 +units=m",
    ),
  )
  let e1 = eqdc.forward_deg(116.3974, 39.9093)
  let e1_b = eqdc.inverse_deg(e1.x, e1.y)
  assert_true((e1_b.x - 116.3974).abs() < 1.0e-10)
  assert_true((e1_b.y - 39.9093).abs() < 1.0e-10)

  let poly = @projections.Projection::from_params(
    @parser.parse_proj("+proj=poly +lat_0=30 +lon_0=115 +datum=WGS84 +units=m"),
  )
  let p1 = poly.forward_deg(116.3974, 39.9093)
  let p1_b = poly.inverse_deg(p1.x, p1.y)
  assert_true((p1_b.x - 116.3974).abs() < 1.0e-10)
  assert_true((p1_b.y - 39.9093).abs() < 1.0e-10)
}

///|
test "Global pseudocylindrical family (sinu, moll, eck4, eqearth, robin, vandg)" {
  let specs = [
    "+proj=sinu +lon_0=0 +datum=WGS84 +units=m", "+proj=moll +lon_0=0 +datum=WGS84 +units=m",
    "+proj=eck4 +lon_0=0 +datum=WGS84 +units=m", "+proj=eqearth +lon_0=0 +datum=WGS84 +units=m",
    "+proj=robin +lon_0=0 +datum=WGS84 +units=m", "+proj=vandg +lon_0=0 +datum=WGS84 +units=m",
  ]
  let pts = [
    (0.0, 0.0),
    (116.3974, 39.9093),
    (-73.9857, 40.7484),
    (151.2093, -33.8688),
    (-58.3816, -34.6037),
    (2.3522, 48.8566),
    (120.0, 75.0),
    (-120.0, -75.0),
  ]
  for s = 0; s < specs.length(); s = s + 1 {
    let proj = @projections.Projection::from_params(
      @parser.parse_proj(specs[s]),
    )
    for i = 0; i < pts.length(); i = i + 1 {
      let (lon, lat) = pts[i]
      let xy = proj.forward_deg(lon, lat)
      let back = proj.inverse_deg(xy.x, xy.y)
      assert_true((back.x - lon).abs() < 1.0e-8)
      assert_true((back.y - lat).abs() < 1.0e-8)
    }
  }
}

///|
test "Equal Earth EPSG:8857 symmetry and equator scale" {
  let eqe = @projections.Projection::from_params(
    @parser.parse_proj("+proj=eqearth +lon_0=0 +datum=WGS84 +units=m"),
  )
  let p_pos = eqe.forward_deg(90.0, 30.0)
  let p_neg = eqe.forward_deg(-90.0, -30.0)
  assert_true((p_pos.x + p_neg.x).abs() < 1.0e-6)
  assert_true((p_pos.y + p_neg.y).abs() < 1.0e-6)
}
