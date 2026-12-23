///|
test "web_api transform, CRS format conversion, distortion, geodesic, grid, and benchmark" {
  let t = @web_api.transform_point_json(
    "EPSG:4326", "EPSG:32650", 116.3974, 39.9093,
  )
  assert_true(t.contains("\"ok\":true"))
  assert_true(t.contains("448494."))

  let c = @web_api.convert_crs_json("EPSG:4527", "CGCS2000_Z39")
  assert_true(c.contains("PROJCS"))
  assert_true(c.contains("PROJCRS"))
  assert_true(c.contains("ProjectedCRS"))

  let d = @web_api.compute_distortion_json("EPSG:32650", 117.0, 40.0)
  assert_true(d.contains("0.9996"))

  let r = @web_api.geodesic_route_json(116.3974, 39.9093, -73.9857, 40.7484, 16)
  assert_true(r.contains("11010.38"))

  let g = @web_api.grid_encode_all_json(116.3974, 39.9093, 12)
  assert_true(g.contains("50SMK4849417864"))
  assert_true(g.contains("OM89ev"))

  let dec = @web_api.grid_decode_json("mgrs", "50SMK4849417864")
  assert_true(dec.contains("\"ok\":true"))

  let topo = @web_api.topocentric_json(
    116.3974, 39.9093, 50.0, 118.0, 41.0, 550000.0,
  )
  assert_true(topo.contains("\"above_horizon\":true"))

  let chk = @web_api.benchmark_batch("EPSG:32650", 1000)
  assert_true(chk > 0.0)
}

///|
test "web_api geodesic circle, polygon metrics, EPSG search, DMS, China shift, and GeoJSON area distortion" {
  let circ = @web_api.geodesic_circle_json(116.3974, 39.9093, 1000.0, 36)
  assert_true(circ.contains("\"ok\":true"))
  assert_true(circ.contains("\"area_km2\":"))

  let pm = @web_api.polygon_metrics_json(
    "[[[116.0,39.0],[117.0,39.0],[117.0,40.0],[116.0,40.0],[116.0,39.0]]]",
  )
  assert_true(pm.contains("\"area_km2\":"))
  assert_true(pm.contains("\"perimeter_km\":"))

  let s = @web_api.search_epsg_json("CGCS2000", 10)
  assert_true(s.contains("4490"))

  let rec = @web_api.recommend_epsg_json(116.3974, 39.9093)
  assert_true(rec.contains("4527"))

  let dms = @web_api.parse_format_dms_json(
    "116°23'50.64\"E", "39°54'33.48\"N",
  )
  assert_true(dms.contains("116.3974"))

  let cn = @web_api.china_transform_json("gcj02_to_wgs84", 116.4038, 39.9151)
  assert_true(cn.contains("\"offset_m\":"))

  let gj_aea = @web_api.reproject_geojson_json(
    "{\"type\":\"Polygon\",\"coordinates\":[[[100,30],[110,30],[110,40],[100,40],[100,30]]]}",
    "EPSG:4326", "+proj=aea +lat_1=25 +lat_2=47 +lon_0=105 +ellps=GRS80 +units=m",
    0.5,
  )
  assert_true(gj_aea.contains("\"ellipsoidal_area_km2\":"))
  assert_true(gj_aea.contains("\"area_distortion_pct\":"))

  let flat = @web_api.project_flat_coords("EPSG:32650", [
    116.3974, 39.9093, 121.4737, 31.2304,
  ])
  assert_eq(flat.length(), 4)
  assert_true((flat[0] - 448494.0839).abs() < 0.01)

  let meas = @web_api.measure_polyline_json(
    "[[116.3974,39.9093],[121.4737,31.2304],[104.0668,30.5728]]",
  )
  assert_true(meas.contains("\"total_km\":"))
  assert_true(meas.contains("\"area_km2\":"))

  for cid = 0; cid < 8; cid = cid + 1 {
    let acc = @web_api.benchmark_case(cid, 50)
    assert_true(!acc.is_nan() && !acc.is_inf() && acc != -1.0)
  }

  let shp_demo = @web_api.convert_vector_json(
    "demo_shp_cgcs2000", "", "", "auto", "EPSG:4326", "none", "geojson",
  )
  assert_true(shp_demo.contains("\"ok\":true"))
  assert_true(shp_demo.contains("\"format\":\"Shapefile\""))
  assert_true(shp_demo.contains("\"area_km2\":"))

  // Verify batch flat distortion for WebMercator (equator s~1, 60N s~4, conformal omega~0)
  // vs Equal Earth (everywhere s~1)
  let dist_wm = @web_api.compute_distortion_flat("EPSG:3857", [
    0.0, 0.0, 10.0, 60.0,
  ])
  assert_eq(dist_wm.length(), 4)
  assert_true((dist_wm[0] - 1.0).abs() < 0.02)
  assert_true((dist_wm[2] - 4.0).abs() < 0.1)
  assert_true(dist_wm[3] < 0.05)

  let dist_eq = @web_api.compute_distortion_flat("EPSG:8857", [10.0, 60.0])
  assert_true((dist_eq[0] - 1.0).abs() < 0.01)
}
