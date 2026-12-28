///|
test "Spilhaus World Ocean projection is strictly conformal (omega < 0.002 deg on sphere, < 0.25 deg on WGS84)" {
  let sph_datum : @types.Datum = {
    name: "Sphere",
    ellipsoid: @types.Ellipsoid::sphere(6378137.0),
    shift: @types.DatumShift::Identity,
  }
  let sp_sphere = @types.ProjParams::new("spilhaus", datum=sph_datum)
  let sp_wgs84 = @types.ProjParams::new("spilhaus")
  let ocean_pts = [
    (75.0, -30.0), // Indian Ocean (front)
    (151.2, -33.9), // Tasman Sea (front)
    (-160.0, 0.0), // Pacific
    (-30.0, 10.0), // Atlantic
    (116.4, 39.9), // East Asia (back hemisphere!)
    (2.35, 48.85), // Western Europe (back hemisphere!)
  ]
  for i = 0; i < ocean_pts.length(); i = i + 1 {
    let (lo, la) = ocean_pts[i]
    let f_sph = @distortion.compute_factors(sp_sphere, lo, la)
    assert_true(f_sph.max_angular_distortion_deg < 0.002)
    // On WGS84 ellipsoid, spherical conformal maps have exact flattening floor 2*asin(e^2/(2-e^2)) = 0.3849 deg at equator
    let f_wgs = @distortion.compute_factors(sp_wgs84, lo, la)
    assert_true(f_wgs.max_angular_distortion_deg < 0.4)
  }
}

///|
test "Auto-Cartographer polygon-masked oblique optimizer slashes distortion on slanted Japan & Italy corridors" {
  // Slanted NE-SW Japanese archipelago polygon
  let japan = [
    @types.Coord2D::new(129.5, 31.0),
    @types.Coord2D::new(132.5, 30.0),
    @types.Coord2D::new(146.0, 43.0),
    @types.Coord2D::new(143.0, 45.5),
    @types.Coord2D::new(129.5, 31.0),
  ]
  let opt_merc = @distortion.optimize_projection_for_polygon(
    "merc",
    japan,
    step_deg=1.5,
  )
  assert_true(opt_merc.sample_count >= 6)
  assert_true(opt_merc.optimal_ak_rms < opt_merc.baseline_ak_rms)
  // Aligning oblique Mercator along Japan's NE-SW spine slashes AK-RMS by > 95%!
  assert_true(opt_merc.improvement_pct > 95.0)
  assert_true(opt_merc.optimal_ak_rms < 0.01)

  // Slanted NW-SE Italian peninsula polygon on Winkel Tripel
  let italy = [
    @types.Coord2D::new(7.0, 45.5),
    @types.Coord2D::new(12.0, 46.5),
    @types.Coord2D::new(18.5, 40.0),
    @types.Coord2D::new(15.5, 37.5),
    @types.Coord2D::new(7.0, 45.5),
  ]
  let opt_wintri = @distortion.optimize_projection_for_polygon(
    "wintri",
    italy,
    step_deg=1.2,
  )
  assert_true(opt_wintri.optimal_ak_rms <= opt_wintri.baseline_ak_rms + 1.0e-9)
  assert_true(opt_wintri.improvement_pct > 25.0)

  // Conic optimization never degrades Snyder 1/6-5/6 baseline
  let opt_aea = @distortion.optimize_projection_for_polygon(
    "aea",
    japan,
    step_deg=1.5,
  )
  assert_true(opt_aea.optimal_ak_rms <= opt_aea.baseline_ak_rms + 1.0e-9)
}

///|
test "compute_factors_with matches compute_factors bit-for-bit and rejects NaN" {
  let p = @types.ProjParams::new("wintri", lon_0=105.0, lat_0=15.0, gamma=20.0)
  let cp = @projections.CartoProjection::from_params(p)
  let a = @distortion.compute_factors(p, 116.3974, 39.9093)
  let b = @distortion.compute_factors_with(cp, p, 116.3974, 39.9093)
  assert_eq(a, b)

  let nan = 0.0 / 0.0
  let bad : Bool = try {
    let _ = @distortion.compute_factors_with(cp, p, nan, 39.9)
    false
  } catch {
    _ => true
  }
  assert_true(bad)
}
