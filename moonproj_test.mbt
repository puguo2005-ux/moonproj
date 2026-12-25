///|
test "top-level facade projects all 29 projections and runs Airy-Kavrayskiy ranking" {
  let ids = @moonproj.list_projections()
  assert_eq(ids.length(), 29)
  for i = 0; i < ids.length(); i = i + 1 {
    let p = @moonproj.params(
      ids[i],
      lon_0=105.0,
      lat_0=35.0,
      lat_1=25.0,
      lat_2=47.0,
    )
    let cp = @moonproj.projection(p)
    let out = cp.forward_deg(116.4, 39.9)
    assert_true(!out.x.is_nan() && !out.y.is_nan())
  }
  let ranked = @moonproj.rank_projections(
    73.0,
    18.0,
    135.0,
    54.0,
    step_deg=10.0,
  )
  assert_true(ranked.length() >= 15)
  assert_true(ranked[0].score > 85.0)
}

///|
test "top-level headless SVG compiler and ecosystem interop work seamlessly" {
  let box_ring = [
    @types.Coord2D::new(75.0, 20.0),
    @types.Coord2D::new(130.0, 20.0),
    @types.Coord2D::new(130.0, 50.0),
    @types.Coord2D::new(75.0, 50.0),
    @types.Coord2D::new(75.0, 20.0),
  ]
  let feat = @types.CartoFeature::new("CHN", "China", [box_ring])
  let svg = @moonproj.render_svg_map(@moonproj.params("goode"), [feat])
  assert_true(svg.contains("<svg"))
  assert_true(svg.contains("data-id=\"CHN\""))

  let crs_res = @moonproj.mooncrs_transform(
    "EPSG:4326", "EPSG:3857", 116.3974, 39.9093,
  )
  assert_true(crs_res.x > 1.2e7)

  let route = @moonproj.geodesic_route(116.4, 39.9, -74.0, 40.7, steps=24)
  assert_true(route.geodesic_km > 10900.0)
}
