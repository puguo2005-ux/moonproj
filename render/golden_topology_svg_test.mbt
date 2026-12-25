///|
/// Real-world Natural Earth 1:50m cartographic topology regression tests:
/// - Fiji (`FJI`) crossing the ±180° antimeridian
/// - Antarctica (`ATA`) South Polar cap closure
/// - Greenland (`GRL`) straddling Goode Homolosine's -40° northern interruption cut

///|
fn fiji_ring() -> Array[@types.Coord2D] {
  [
    @types.Coord2D::new(179.95, -16.17),
    @types.Coord2D::new(-179.6, -16.35),
    @types.Coord2D::new(-179.7, -16.85),
    @types.Coord2D::new(179.56, -16.64),
    @types.Coord2D::new(179.2, -16.71),
    @types.Coord2D::new(178.71, -16.98),
    @types.Coord2D::new(178.58, -16.62),
    @types.Coord2D::new(179.55, -16.25),
    @types.Coord2D::new(179.95, -16.17),
  ]
}

///|
fn antarctica_ring() -> Array[@types.Coord2D] {
  [
    @types.Coord2D::new(-57.02, -63.37),
    @types.Coord2D::new(-62.38, -70.36),
    @types.Coord2D::new(-82.61, -78.41),
    @types.Coord2D::new(-36.24, -78.77),
    @types.Coord2D::new(16.71, -70.4),
    @types.Coord2D::new(56.15, -66.63),
    @types.Coord2D::new(100.89, -66.36),
    @types.Coord2D::new(157.48, -69.31),
    @types.Coord2D::new(168.61, -83.07),
    @types.Coord2D::new(180.0, -89.8),
    @types.Coord2D::new(-180.0, -89.8),
    @types.Coord2D::new(-162.2, -83.52),
    @types.Coord2D::new(-135.36, -74.69),
    @types.Coord2D::new(-86.79, -73.36),
    @types.Coord2D::new(-57.02, -63.37),
  ]
}

///|
fn greenland_ring() -> Array[@types.Coord2D] {
  [
    @types.Coord2D::new(-29.95, 83.56),
    @types.Coord2D::new(-20.15, 80.01),
    @types.Coord2D::new(-22.29, 72.12),
    @types.Coord2D::new(-32.16, 67.99),
    @types.Coord2D::new(-41.05, 63.51),
    @types.Coord2D::new(-44.12, 59.83),
    @types.Coord2D::new(-51.71, 64.21),
    @types.Coord2D::new(-53.02, 70.3),
    @types.Coord2D::new(-66.67, 75.98),
    @types.Coord2D::new(-72.16, 77.96),
    @types.Coord2D::new(-62.99, 81.21),
    @types.Coord2D::new(-44.73, 81.78),
    @types.Coord2D::new(-36.61, 83.54),
    @types.Coord2D::new(-29.95, 83.56),
  ]
}

///|
test "topology regression: Fiji antimeridian split has zero wrap-around streaks across global projections" {
  let proj_ids = ["wintri", "natearth", "eqearth", "robin", "hammer"]
  for i = 0; i < proj_ids.length(); i = i + 1 {
    let p = @types.ProjParams::new(proj_ids[i], lon_0=0.0)
    let pieces = @render.clip_and_project_polygon(
      p,
      fiji_ring(),
      tolerance_m=50000.0,
    )
    // Straddling ±180° at lon_0=0 must split cleanly into 2 pieces (east & west edges)
    assert_true(pieces.length() >= 2)
    // Verify no single edge leaps across the globe (> 5,000 km)
    for k = 0; k < pieces.length(); k = k + 1 {
      let poly = pieces[k]
      for j = 1; j < poly.length(); j = j + 1 {
        let jump = @math.hypot(
          poly[j].x - poly[j - 1].x,
          poly[j].y - poly[j - 1].y,
        )
        assert_true(jump < 5.0e6)
      }
    }
  }
}

///|
test "topology regression: Greenland splits cleanly across Goode -40° northern interruption cut" {
  let p = @types.ProjParams::new("goode", lon_0=0.0)
  let pieces = @render.clip_and_project_polygon(
    p,
    greenland_ring(),
    tolerance_m=50000.0,
  )
  // Greenland spans -72°..-20° so Goode's -40° cut must split it into NW and NE lobe pieces
  assert_true(pieces.length() >= 2)
  // Verify no edge bridges across the North Atlantic interruption gap (> 4,000 km)
  for k = 0; k < pieces.length(); k = k + 1 {
    let poly = pieces[k]
    for j = 1; j < poly.length(); j = j + 1 {
      let jump = @math.hypot(
        poly[j].x - poly[j - 1].x,
        poly[j].y - poly[j - 1].y,
      )
      assert_true(jump < 4.0e6)
    }
  }
}

///|
test "topology regression: Antarctica + Fiji + Greenland compile cleanly into headless SVG across projections" {
  let features = [
    @types.CartoFeature::new("FJI", "Fiji", [fiji_ring()]),
    @types.CartoFeature::new("ATA", "Antarctica", [antarctica_ring()]),
    @types.CartoFeature::new("GRL", "Greenland", [greenland_ring()]),
  ]
  let projs = [
    @types.ProjParams::new("goode", lon_0=0.0),
    @types.ProjParams::new("wintri", lon_0=105.0, lat_0=15.0, gamma=20.0),
    @types.ProjParams::new("ortho", lon_0=0.0, lat_0=-85.0),
  ]
  for i = 0; i < projs.length(); i = i + 1 {
    let svg = @render.render_svg_map(
      projs[i],
      features,
      config=@render.SvgMapConfig::default(
        title="Topology Regression Map",
        show_graticule=true,
        show_tissot=false,
      ),
    )
    assert_true(svg.contains("<svg"))
    assert_true(svg.contains("</svg>"))
    assert_true(!svg.contains("NaN"))
    assert_true(!svg.contains("Infinity"))
  }
}
