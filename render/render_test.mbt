///|
fn sample_box_feature() -> @types.CartoFeature {
  let ring = [
    @types.Coord2D::new(75.0, 20.0),
    @types.Coord2D::new(130.0, 20.0),
    @types.Coord2D::new(130.0, 50.0),
    @types.Coord2D::new(75.0, 50.0),
    @types.Coord2D::new(75.0, 20.0),
  ]
  @types.CartoFeature::new("CHN", "China", [ring])
}

///|
test "headless SVG compiler renders Equal Earth, Goode 6-lobe, Orthographic & oblique Winkel Tripel" {
  let feats = [sample_box_feature()]

  let svg_eq = @render.render_svg_map(
    @types.ProjParams::new("eqearth", lon_0=105.0),
    feats,
    config=@render.SvgMapConfig::default(
      title="Equal Earth World",
      show_tissot=true,
      highlight_id="CHN",
    ),
  )
  assert_true(svg_eq.contains("<svg"))
  assert_true(svg_eq.contains("id=\"ocean\""))
  assert_true(svg_eq.contains("id=\"graticule\""))
  assert_true(svg_eq.contains("id=\"tissot\""))
  assert_true(svg_eq.contains("data-id=\"CHN\""))

  let svg_goode = @render.render_svg_map(
    @types.ProjParams::new("goode", lon_0=0.0),
    feats,
    config=@render.SvgMapConfig::default(
      theme=@render.SvgTheme::ClassicAtlas,
      title="Interrupted Goode Homolosine",
    ),
  )
  assert_true(svg_goode.contains("<svg"))
  assert_true(svg_goode.contains("data-id=\"CHN\""))

  let svg_ortho = @render.render_svg_map(
    @types.ProjParams::new("ortho", lon_0=105.0, lat_0=35.0),
    feats,
    config=@render.SvgMapConfig::default(theme=@render.SvgTheme::Blueprint),
  )
  assert_true(svg_ortho.contains("<svg"))
  assert_true(svg_ortho.contains("data-id=\"CHN\""))

  let svg_oblique = @render.render_svg_map(
    @types.ProjParams::new("wintri", lon_0=105.0, lat_0=25.0, gamma=30.0),
    feats,
  )
  assert_true(svg_oblique.contains("<svg"))
}

///|
test "synchronized flat coordinate morphing interpolates smoothly" {
  let a = [0.0, 10.0, 100.0, -50.0]
  let b = [100.0, 30.0, 200.0, 50.0]
  let mid = @render.morph_coords_flat(a, b, 0.5)
  assert_eq(mid.length(), 4)
  assert_true((mid[0] - 50.0).abs() < 1.0e-9)
  assert_true((mid[1] - 20.0).abs() < 1.0e-9)
  assert_true((mid[2] - 150.0).abs() < 1.0e-9)
  assert_true((mid[3] - 0.0).abs() < 1.0e-9)
}

///|
test "headless SVG compiler escapes XML metadata and handles empty feature list cleanly" {
  let svg = @render.render_svg_map(
    @types.ProjParams::new("natearth", lon_0=0.0),
    [],
    config=@render.SvgMapConfig::default(
      title="World <Map> & \"Atlas\"",
      show_graticule=true,
      show_tissot=false,
    ),
  )
  assert_true(svg.contains("&lt;Map&gt; &amp; &quot;Atlas&quot;"))
  assert_true(svg.contains("</svg>"))
  assert_true(!svg.contains("NaN"))
}
