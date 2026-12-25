///|
test "web_api flat projection, clipping, ranking, SVG compilation, interop and benchmarks" {
  let coords : FixedArray[Double] = [116.4, 39.9, -74.0, 40.7, 0.0, 0.0]
  let out = @web_api.project_flat_carto(
    "wintri",
    105.0,
    15.0,
    10.0,
    0.0 / 0.0,
    0.0 / 0.0,
    coords,
  )
  assert_eq(out.length(), 6)
  assert_true(!out[0].is_nan() && !out[1].is_nan())

  let ring : FixedArray[Double] = [
    75.0, 20.0, 130.0, 20.0, 130.0, 50.0, 75.0, 50.0, 75.0, 20.0,
  ]
  let clipped = @web_api.clip_project_ring_flat(
    "goode",
    0.0,
    0.0,
    0.0,
    0.0 / 0.0,
    0.0 / 0.0,
    ring,
    60000.0,
  )
  assert_true(clipped.length() >= 8)

  let rank_str = @web_api.rank_projections_json(
    73.0, 18.0, 135.0, 54.0, 12.0, "balanced",
  )
  assert_true(rank_str.contains("\"ok\":true"))
  assert_true(rank_str.contains("airy_kavrayskiy_rms"))

  let feat_json = "[{\"id\":\"CHN\",\"name\":\"China\",\"rings\":[[[75,20],[130,20],[130,50],[75,50],[75,20]]]}]"
  let svg_str = @web_api.compile_svg_map_json(
    "goode",
    0.0,
    0.0,
    0.0,
    0.0 / 0.0,
    0.0 / 0.0,
    "ocean",
    "Test Map",
    true,
    false,
    "CHN",
    feat_json,
  )
  assert_true(svg_str.contains("\"ok\":true"))
  assert_true(svg_str.contains("<svg"))

  let crs_str = @web_api.mooncrs_transform_json(
    "EPSG:4326", "EPSG:3857", 116.3974, 39.9093,
  )
  assert_true(crs_str.contains("\"ok\":true"))
  assert_true(crs_str.contains("report_text"))

  let route_str = @web_api.geodesic_route_json(116.4, 39.9, -74.0, 40.7, 16)
  assert_true(route_str.contains("\"ok\":true"))
  assert_true(route_str.contains("geodesic_km"))

  let cn_str = @web_api.china_convert_json("wgs84_to_gcj02", 116.3974, 39.9093)
  assert_true(cn_str.contains("\"ok\":true"))

  for cid = 0; cid < 5; cid = cid + 1 {
    let chk = @web_api.benchmark_case(cid, 40)
    assert_true(!chk.is_nan())
  }
}

///|
test "batch_distortion_flat returns exact scale & omega pairs with zero JSON overhead" {
  let pts : FixedArray[Double] = [116.4, 39.9, 0.0, 0.0, 2.35, 48.85]
  let out = @web_api.batch_distortion_flat(
    "eqearth",
    105.0,
    0.0,
    0.0,
    0.0 / 0.0,
    0.0 / 0.0,
    pts,
  )
  assert_eq(out.length(), 6)
  // Equal Earth has areal scale s ≈ 1.0 everywhere
  assert_true((out[0] - 1.0).abs() < 0.02)
  assert_true((out[2] - 1.0).abs() < 0.02)
  assert_true((out[4] - 1.0).abs() < 0.02)
}

///|
test "classify_choropleth_json and compile_choropleth_svg_json work end-to-end" {
  let nan = 0.0 / 0.0
  let vals : FixedArray[Double] = [4.0, 5.0, nan, 14.0, 15.0, 95.0, 100.0]
  let res = @web_api.classify_choropleth_json(vals, 3, "jenks", "ylgnbu")
  assert_true(res.contains("\"ok\":true"))
  assert_true(res.contains("\"method\":\"Fisher-Jenks\""))
  assert_true(res.contains("\"gvf\":"))
  assert_true(res.contains("-1")) // missing NaN maps to -1

  let feat_json = "[{\"id\":\"CHN\",\"name\":\"China\",\"rings\":[[[75,20],[130,20],[130,50],[75,50],[75,20]]]},{\"id\":\"AUS\",\"name\":\"Australia\",\"rings\":[[[114,-38],[152,-38],[152,-12],[114,-12],[114,-38]]]}]"
  let val_json = "{\"CHN\":9411,\"AUS\":7692}"
  let svg_res = @web_api.compile_choropleth_svg_json(
    "wintri",
    105.0,
    15.0,
    20.0,
    0.0 / 0.0,
    0.0 / 0.0,
    "atlas",
    "Choropleth Test",
    true,
    false,
    true,
    true,
    true,
    116.4,
    39.9,
    "",
    "jenks",
    "viridis",
    2,
    "Area",
    "k km²",
    feat_json,
    val_json,
  )
  assert_true(svg_res.contains("\"ok\":true"))
  assert_true(svg_res.contains("id=\\\"choropleth-legend\\\""))
  assert_true(svg_res.contains("id=\\\"scale-bar\\\""))
  assert_true(svg_res.contains("id=\\\"compass\\\""))
  assert_true(svg_res.contains("id=\\\"neatline\\\""))

  let japan_ring : FixedArray[Double] = [
    129.5, 31.0, 132.5, 30.0, 146.0, 43.0, 143.0, 45.5, 129.5, 31.0,
  ]
  let opt_str = @web_api.optimize_projection_json("merc", japan_ring, 1.5)
  assert_true(opt_str.contains("\"ok\":true"))
  assert_true(opt_str.contains("\"improvement_pct\":"))
}
