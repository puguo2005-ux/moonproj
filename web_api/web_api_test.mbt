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
