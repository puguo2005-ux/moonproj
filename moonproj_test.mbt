///|
test "root facade wgs84 ecef round-trip" {
  let ecef = @moonproj.geodetic_to_ecef_wgs84(121.4737, 31.2304, 10.0)
  let back = @moonproj.ecef_to_geodetic_wgs84(ecef)
  assert_true((back.x - 121.4737).abs() < 1.0e-10)
  assert_true((back.y - 31.2304).abs() < 1.0e-10)
  assert_true((back.z - 10.0).abs() < 1.0e-6)
}

///|
test "Transformer EPSG:4326 <-> EPSG:3857 respects @null nadgrids" {
  let tf = @moonproj.Transformer::from_epsg(4326, 3857)
  let p = tf.forward(116.3974, 39.9093)
  assert_true((p.x - 12957299.297661).abs() < 1.0e-4)
  assert_true((p.y - 4852770.743167).abs() < 1.0e-4)

  let back = tf.inverse(p.x, p.y)
  assert_true((back.x - 116.3974).abs() < 1.0e-10)
  assert_true((back.y - 39.9093).abs() < 1.0e-10)
}

///|
test "Transformer projected-to-projected UTM 50N <-> CGCS2000 3-deg Zone 39" {
  let tf_wgs_utm = @moonproj.Transformer::from_epsg(4326, 32650)
  let utm_bj = tf_wgs_utm.forward(116.3974, 39.9093)

  let tf_utm_gk = @moonproj.Transformer::from_str("EPSG:32650", "EPSG:4527")
  let gk_bj = tf_utm_gk.forward(utm_bj.x, utm_bj.y)
  assert_true((gk_bj.x - 39448473.4733).abs() < 0.01)
  assert_true((gk_bj.y - 4419632.1134).abs() < 0.01)

  let back_utm = tf_utm_gk.inverse(gk_bj.x, gk_bj.y)
  assert_true((back_utm.x - utm_bj.x).abs() < 1.0e-4)
  assert_true((back_utm.y - utm_bj.y).abs() < 1.0e-4)
}

///|
test "Transformer batch forward/inverse and datum shift Beijing54 <-> WGS84" {
  let bj54_crs = @moonproj.CRS::from_proj(
    "+proj=tmerc +lat_0=0 +lon_0=117 +k=1 +x_0=500000 +y_0=0 +ellps=krass +towgs84=15.8,-154.4,-82.3,0,0,0,0 +units=m",
  )
  let wgs84_crs = @moonproj.CRS::from_epsg(4326)
  let tf = @moonproj.Transformer::new(wgs84_crs, bj54_crs)

  let pts = [
    @types.Coord2D::new(116.3974, 39.9093),
    @types.Coord2D::new(117.2009, 39.0842),
    @types.Coord2D::new(116.0, 40.5),
  ]
  let projected = tf.forward_batch(pts)
  assert_eq(projected.length(), 3)
  let restored = tf.inverse_batch(projected)
  for i = 0; i < pts.length(); i = i + 1 {
    assert_true((restored[i].x - pts[i].x).abs() < 1.0e-7)
    assert_true((restored[i].y - pts[i].y).abs() < 1.0e-7)
  }
}

///|
test "one-shot transform helper supports mixed EPSG and PROJ strings" {
  let china_lcc = "+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +datum=WGS84 +units=m"
  let p = @moonproj.transform("EPSG:4326", china_lcc, 116.3974, 39.9093)
  assert_true((p.x - 956437.506186).abs() < 1.0e-4)
  assert_true((p.y - 4654737.655291).abs() < 1.0e-4)
}

///|
test "CRS::from_str and to_wkt1/to_wkt2/to_projjson end-to-end equivalence" {
  let crs_epsg = @moonproj.CRS::from_epsg(4527)
  let wkt1 = crs_epsg.to_wkt1(name="CGCS2000_GK_39")
  let wkt2 = crs_epsg.to_wkt2(name="CGCS2000_GK_39")
  let pjson = crs_epsg.to_projjson(name="CGCS2000_GK_39")
  let p1 = @moonproj.transform("EPSG:4326", "EPSG:4527", 116.3974, 39.9093)
  let p2 = @moonproj.transform("EPSG:4326", wkt1, 116.3974, 39.9093)
  let p3 = @moonproj.transform("EPSG:4326", wkt2, 116.3974, 39.9093)
  let p4 = @moonproj.transform("EPSG:4326", pjson, 116.3974, 39.9093)
  assert_true((p1.x - p2.x).abs() < 1.0e-6)
  assert_true((p1.y - p2.y).abs() < 1.0e-6)
  assert_true((p1.x - p3.x).abs() < 1.0e-6)
  assert_true((p1.y - p3.y).abs() < 1.0e-6)
  assert_true((p1.x - p4.x).abs() < 1.0e-6)
  assert_true((p1.y - p4.y).abs() < 1.0e-6)
}

///|
test "Extended national EPSG grids (France 2154, Japan 6677, Hong Kong 2326, Taiwan 3826, Korea 5179)" {
  let cases = [
    (2154, 2.3522, 48.8566), // Paris Lambert-93
    (6677, 139.6917, 35.6895), // Tokyo JGD2011 Zone IX
    (2326, 114.1694, 22.3193), // Hong Kong 1980 Grid
    (3826, 121.5654, 25.033), // Taipei TWD97 TM2
    (5179, 126.978, 37.5665), // Seoul Korea 2000
    (7856, 151.2093, -33.8688), // Sydney GDA2020 MGA56
    (25832, 10.0, 52.0), // Germany ETRS89 UTM32N
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (epsg, lon, lat) = cases[i]
    let tf = @moonproj.Transformer::from_epsg(4326, epsg)
    let xy = tf.forward(lon, lat)
    let back = tf.inverse(xy.x, xy.y)
    // 2D cross-ellipsoid (EPSG:2326 uses International 1924 vs WGS84) drops height h
    let tol = if epsg == 2326 { 1.0e-5 } else { 1.0e-9 }
    assert_true((back.x - lon).abs() < tol)
    assert_true((back.y - lat).abs() < tol)
  }
}
