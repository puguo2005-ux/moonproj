///|
test "Fisher-Jenks DP matches exact brute-force optimal breaks & GVF" {
  let data = [
    98.0, 4.0, 42.0, 15.0, 5.0, 100.0, 12.0, 6.0, 40.0, 16.0, 95.0, 7.0, 14.0, 45.0,
    13.0,
  ]
  // Exact brute-force 3-class optimal: [4, 16, 45, 100], GVF = 0.9886231780095092
  let cb3 = @render.classify_values(
    data,
    num_classes=3,
    scheme=@render.ClassMethod::Jenks,
    ramp=@render.ColorRamp::YlGnBu,
  )
  assert_eq(cb3.num_classes, 3)
  assert_eq(cb3.bounds, [4.0, 16.0, 45.0, 100.0])
  assert_true((cb3.gvf - 0.9886231780095092).abs() < 1.0e-12)
  assert_eq(cb3.counts, [9, 3, 3])
  assert_eq(cb3.colors.length(), 3)

  // Exact brute-force 4-class optimal: [4, 7, 16, 45, 100], GVF = 0.9977158261158473
  let cb4 = @render.classify_values(
    data,
    num_classes=4,
    scheme=@render.ClassMethod::Jenks,
    ramp=@render.ColorRamp::Viridis,
  )
  assert_eq(cb4.num_classes, 4)
  assert_eq(cb4.bounds, [4.0, 7.0, 16.0, 45.0, 100.0])
  assert_true((cb4.gvf - 0.9977158261158473).abs() < 1.0e-12)
  assert_eq(cb4.counts, [4, 5, 3, 3])

  // Optimality invariant: Jenks GVF >= Quantile GVF and >= Equal-Interval GVF
  let q4 = @render.classify_values(
    data,
    num_classes=4,
    scheme=@render.ClassMethod::Quantile,
  )
  let eq4 = @render.classify_values(
    data,
    num_classes=4,
    scheme=@render.ClassMethod::EqualInterval,
  )
  assert_true(cb4.gvf >= q4.gvf - 1.0e-12)
  assert_true(cb4.gvf >= eq4.gvf - 1.0e-12)
}

///|
test "choropleth classifier numerical stability on large offsets, negatives, NaN and degenerate data" {
  // Large-magnitude shift (1e12) must not suffer catastrophic cancellation
  let big = [1.0e12 + 1.0, 1.0e12 + 2.0, 1.0e12 + 100.0, 1.0e12 + 101.0]
  let cb_big = @render.classify_values(
    big,
    num_classes=2,
    scheme=@render.ClassMethod::Jenks,
  )
  assert_eq(cb_big.num_classes, 2)
  assert_eq(cb_big.bounds[1], 1.0e12 + 2.0)
  assert_true(cb_big.gvf > 0.999)

  // Negative & NaN/Inf values
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  let neg = [-50.0, nan, -48.0, inf, 0.0, 2.0, 40.0, 42.0]
  let cb_neg = @render.classify_values(
    neg,
    num_classes=3,
    scheme=@render.ClassMethod::Jenks,
  )
  assert_eq(cb_neg.num_classes, 3)
  assert_eq(cb_neg.bounds, [-50.0, -48.0, 2.0, 42.0])
  assert_eq(cb_neg.class_index(nan), None)
  assert_eq(cb_neg.class_index(-49.0), Some(0))
  assert_eq(cb_neg.class_index(1.0), Some(1))
  assert_eq(cb_neg.class_index(41.0), Some(2))

  // Constant values & empty array
  let cb_const = @render.classify_values([7.0, 7.0, 7.0], num_classes=5)
  assert_eq(cb_const.num_classes, 1)
  assert_true((cb_const.gvf - 1.0).abs() < 1.0e-12)

  let cb_empty = @render.classify_values([], num_classes=4)
  assert_eq(cb_empty.num_classes, 4)
  assert_eq(cb_empty.counts, [0, 0, 0, 0])
}

///|
test "ColorBrewer and Viridis ramps return exact requested class counts" {
  let ramps = [
    @render.ColorRamp::YlGnBu,
    @render.ColorRamp::OrRd,
    @render.ColorRamp::PuBuGn,
    @render.ColorRamp::Blues,
    @render.ColorRamp::RdYlBu,
    @render.ColorRamp::Viridis,
  ]
  for r = 0; r < ramps.length(); r = r + 1 {
    for k = 2; k <= 8; k = k + 1 {
      let cols = @render.palette_colors(ramps[r], k)
      assert_eq(cols.length(), k)
      assert_true(cols[0].has_prefix("#"))
    }
  }
}

///|
test "publication SVG compiler emits scale bar, gamma-rotated compass, neatline and choropleth legend" {
  let feats = [
    @types.CartoFeature::new("CHN", "China", [
      [
        @types.Coord2D::new(75.0, 20.0),
        @types.Coord2D::new(130.0, 20.0),
        @types.Coord2D::new(130.0, 50.0),
        @types.Coord2D::new(75.0, 50.0),
        @types.Coord2D::new(75.0, 20.0),
      ],
    ]),
    @types.CartoFeature::new("BRA", "Brazil", [
      [
        @types.Coord2D::new(-70.0, -30.0),
        @types.Coord2D::new(-38.0, -30.0),
        @types.Coord2D::new(-38.0, 4.0),
        @types.Coord2D::new(-70.0, 4.0),
        @types.Coord2D::new(-70.0, -30.0),
      ],
    ]),
    @types.CartoFeature::new("AUS", "Australia", [
      [
        @types.Coord2D::new(114.0, -38.0),
        @types.Coord2D::new(152.0, -38.0),
        @types.Coord2D::new(152.0, -12.0),
        @types.Coord2D::new(114.0, -12.0),
        @types.Coord2D::new(114.0, -38.0),
      ],
    ]),
  ]
  let vals : Map[String, Double] = Map([
    ("CHN", 9411.0),
    ("BRA", 8516.0),
    ("AUS", 7692.0),
  ])
  let spec = @render.ChoroplethSpec::new(
    vals,
    num_classes=3,
    scheme=@render.ClassMethod::Jenks,
    ramp=@render.ColorRamp::OrRd,
    legend_title="Area <2026> & Index",
    unit="k km²",
  )
  // Oblique Winkel Tripel with 25° roll should produce a non-zero meridian convergence gamma!
  let p = @types.ProjParams::new("wintri", lon_0=105.0, lat_0=15.0, gamma=25.0)
  let cfg = @render.SvgMapConfig::default(
    theme=@render.SvgTheme::ClassicAtlas,
    title="Publication Test",
    show_scale_bar=true,
    show_compass=true,
    show_neatline=true,
    compass_lon=116.4,
    compass_lat=39.9,
  )
  let (svg, cb) = @render.render_choropleth_svg(p, feats, spec, config=cfg)
  assert_eq(cb.num_classes, 3)
  assert_true(svg.contains("id=\"neatline\""))
  assert_true(svg.contains("id=\"neatline-clip\""))
  assert_true(svg.contains("<title>Publication Test</title>"))
  assert_true(svg.contains("<desc>"))
  assert_true(svg.contains("id=\"scale-bar\""))
  assert_true(svg.contains("id=\"compass\""))
  assert_true(svg.contains("id=\"choropleth-legend\""))
  assert_true(svg.contains("Fisher-Jenks"))
  // Verify XML escaping on legend title
  assert_true(svg.contains("Area &lt;2026&gt; &amp; Index"))
  // Verify no NaN/Infinity or negative-zero artifacts leaked into SVG attributes
  assert_true(!svg.contains("NaN"))
  assert_true(!svg.contains("Infinity"))
  assert_true(!svg.contains("γ=-0°"))
  // Verify non-zero convergence rotation on oblique gamma=25° map
  assert_true(!svg.contains("data-convergence-deg=\"0\""))
}

///|
test "publication SVG elements can be individually disabled cleanly" {
  let p = @types.ProjParams::new("eqearth")
  let cfg = @render.SvgMapConfig::default(
    show_scale_bar=false,
    show_compass=false,
    show_neatline=false,
  )
  let svg = @render.render_svg_map(p, [], config=cfg)
  assert_true(!svg.contains("id=\"scale-bar\""))
  assert_true(!svg.contains("id=\"compass\""))
  assert_true(!svg.contains("id=\"neatline\""))
  assert_true(!svg.contains("id=\"choropleth-legend\""))
}
