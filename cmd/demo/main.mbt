///|
fn main {
  println("==================================================================")
  println(
    "  moonproj v" +
    @moonproj.version +
    " — Pure MoonBit Cartography & SVG Map Engine",
  )
  println("  (Zero-Overlap Cartographic Core + mooncrs & moongeodesy Synergy)")
  println("==================================================================")

  // 1. 27-Projection & 3-Axis Spherical Rotation Showcase
  println(
    "\n[1] 3-Axis Oblique Cartographic Projections (Beijing 116.3974°E, 39.9093°N)",
  )
  let showcase = [
    (
      "Winkel Tripel (Oblique roll 20°)",
      @moonproj.params("wintri", lon_0=105.0, lat_0=15.0, gamma=20.0),
    ),
    ("Natural Earth", @moonproj.params("natearth", lon_0=105.0)),
    ("Interrupted Goode Homolosine", @moonproj.params("goode", lon_0=0.0)),
    ("Hammer Equal-Area", @moonproj.params("hammer", lon_0=105.0)),
    ("Kavrayskiy VII", @moonproj.params("kav7", lon_0=105.0)),
    ("Equal Earth", @moonproj.params("eqearth", lon_0=105.0)),
  ]
  for i = 0; i < showcase.length(); i = i + 1 {
    let (label, p) = showcase[i]
    try {
      let cp = @moonproj.projection(p)
      let pt = cp.forward_deg(116.3974, 39.9093)
      let df = @moonproj.distortion_at(p, 116.3974, 39.9093)
      println(
        "  • " +
        label +
        " -> x=" +
        pt.x.round().to_string() +
        " m, y=" +
        pt.y.round().to_string() +
        " m | area s=" +
        ((df.areal_scale * 1000.0).round() / 1000.0).to_string() +
        "x, omega=" +
        ((df.max_angular_distortion_deg * 100.0).round() / 100.0).to_string() +
        "°",
      )
    } catch {
      e => println("  ! error: \{e}")
    }
  }

  // 2. Airy-Kavrayskiy Automatic Regional Projection Distortion Auditor
  println(
    "\n[2] Airy-Kavrayskiy Regional Projection Audit — China [73°E..135°E, 18°N..54°N]",
  )
  let china_rank = @moonproj.rank_projections(
    73.0,
    18.0,
    135.0,
    54.0,
    step_deg=10.0,
  )
  for i = 0; i < 5 && i < china_rank.length(); i = i + 1 {
    let r = china_rank[i]
    println(
      "  #" +
      (i + 1).to_string() +
      " " +
      r.proj_name +
      " (" +
      r.proj_id +
      ") " +
      "| Score " +
      ((r.score * 10.0).round() / 10.0).to_string() +
      "/100 " +
      "| AK-RMS " +
      ((r.airy_kavrayskiy_rms * 10000.0).round() / 10000.0).to_string() +
      " | Max Angle " +
      ((r.max_angular_deg * 100.0).round() / 100.0).to_string() +
      "°",
    )
  }

  // 3. Headless Pure-MoonBit Choropleth & Publication SVG Vector Map Compiler
  println(
    "\n[3] Fisher-Jenks Choropleth & Publication-Grade SVG Compiler (Scale Bar + γ Compass + Neatline)",
  )
  let sample_land = [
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
  let sample_vals : Map[String, Double] = Map([
    ("CHN", 9411.0),
    ("BRA", 8516.0),
    ("AUS", 7692.0),
  ])
  try {
    let spec = @render.ChoroplethSpec::new(
      sample_vals,
      num_classes=3,
      scheme=@render.ClassMethod::Jenks,
      ramp=@render.ColorRamp::YlGnBu,
      legend_title="Land Area",
      unit="k km²",
    )
    let (svg, cb) = @moonproj.render_choropleth_svg(
      @moonproj.params("goode"),
      sample_land,
      spec,
      config=@render.SvgMapConfig::default(
        title="moonproj Interrupted Goode Choropleth",
        show_tissot=true,
        show_scale_bar=true,
        show_compass=true,
        show_neatline=true,
        highlight_id="CHN",
      ),
    )
    println(
      "  • Fisher-Jenks classes=" +
      cb.num_classes.to_string() +
      " | GVF=" +
      ((cb.gvf * 1000.0).round() / 10.0).to_string() +
      "% | Compiled SVG: " +
      svg.length().to_string() +
      " bytes (zero DOM/FFI)",
    )
  } catch {
    e => println("  ! SVG error: \{e}")
  }

  // 4. Ecosystem Synergy (`wuhaiting321/mooncrs` + `ChrisTu117/moongeodesy`)
  println(
    "\n[4] Ecosystem Interop (Real Dependencies: wuhaiting321/mooncrs + ChrisTu117/moongeodesy)",
  )
  try {
    let r = @moonproj.mooncrs_transform(
      "EPSG:4326", "EPSG:3857", 116.3974, 39.9093,
    )
    println(
      "  • mooncrs EPSG:4326 -> EPSG:3857: (" +
      r.x.round().to_string() +
      ", " +
      r.y.round().to_string() +
      ") | op=" +
      r.operation_code +
      " | accuracy=" +
      r.accuracy_text,
    )
  } catch {
    e => println("  ! mooncrs error: \{e}")
  }
  let route = @moonproj.geodesic_route(
    116.3974,
    39.9093,
    -74.006,
    40.7128,
    steps=32,
  )
  println(
    "  • moongeodesy Beijing -> New York: Geodesic " +
    route.geodesic_km.round().to_string() +
    " km vs Rhumb " +
    route.rhumb_km.round().to_string() +
    " km (saves " +
    route.saved_km.round().to_string() +
    " km)",
  )

  // 5. Auto-Cartographer Polygon-Masked Oblique Optimizer + Spilhaus Ocean + Holed Spherical Clipping
  println(
    "\n[5] Auto-Cartographer Oblique Optimizer, Spilhaus World Ocean & Holed Spherical Clipping",
  )
  let japan_corridor = [
    @types.Coord2D::new(129.5, 31.0),
    @types.Coord2D::new(132.5, 30.0),
    @types.Coord2D::new(146.0, 43.0),
    @types.Coord2D::new(143.0, 45.5),
    @types.Coord2D::new(129.5, 31.0),
  ]
  let opt = @moonproj.optimize_projection("merc", japan_corridor, step_deg=1.5)
  println(
    "  • Auto-Cartographer (Mercator on Japan NE-SW arc): AK-RMS " +
    ((opt.baseline_ak_rms * 10000.0).round() / 10000.0).to_string() +
    " -> " +
    ((opt.optimal_ak_rms * 10000.0).round() / 10000.0).to_string() +
    " (-" +
    ((opt.improvement_pct * 10.0).round() / 10.0).to_string() +
    "%, optimal roll gamma=" +
    ((opt.optimal_params.gamma * 10.0).round() / 10.0).to_string() +
    "°)",
  )
  try {
    let sp = @moonproj.projection(@moonproj.params("spilhaus"))
    let ant = sp.forward_deg(0.0, -89.0)
    let pac = sp.forward_deg(-160.0, 0.0)
    println(
      "  • Spilhaus World Ocean (conformal): Antarctica=(" +
      ant.x.round().to_string() +
      ", " +
      ant.y.round().to_string() +
      ") | Pacific=(" +
      pac.x.round().to_string() +
      ", " +
      pac.y.round().to_string() +
      ")",
    )
  } catch {
    e => println("  ! spilhaus error: \{e}")
  }
  let sa_with_lesotho = @clip.SphericalPolygon::new(
    [
      @types.Coord2D::new(17.0, -34.0),
      @types.Coord2D::new(32.5, -34.0),
      @types.Coord2D::new(32.5, -22.0),
      @types.Coord2D::new(17.0, -22.0),
      @types.Coord2D::new(17.0, -34.0),
    ],
    holes=[
      [
        @types.Coord2D::new(27.0, -30.5),
        @types.Coord2D::new(27.0, -28.6),
        @types.Coord2D::new(29.4, -28.6),
        @types.Coord2D::new(29.4, -30.5),
        @types.Coord2D::new(27.0, -30.5),
      ],
    ],
  )
  let rot_za = @moonproj.rotation_from_center(25.0, center_lat=-29.0)
  let clipped_za = @moonproj.clip_spherical_polygon_circle(
    sa_with_lesotho, rot_za, 89.0,
  )
  println(
    "  • Holed Spherical Clipping (South Africa w/ Lesotho hole): outer pieces=" +
    clipped_za.length().to_string() +
    ", preserved holes=" +
    clipped_za[0].holes.length().to_string(),
  )
}
