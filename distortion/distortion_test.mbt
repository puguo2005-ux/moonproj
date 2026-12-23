///|
test "Conformal projections have zero angular distortion (merc, tmerc, lcc, stere)" {
  let conformal_specs = [
    "+proj=merc +datum=WGS84 +units=m", "+proj=utm +zone=50 +datum=WGS84 +units=m",
    "+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +datum=WGS84 +units=m", "+proj=stere +lat_0=90 +lat_ts=70 +lon_0=-45 +datum=WGS84 +units=m",
  ]
  for i = 0; i < conformal_specs.length(); i = i + 1 {
    let params = @parser.parse_proj(conformal_specs[i])
    let f = @distortion.compute_factors(params, 116.3974, 39.9093)
    assert_true(f.max_angular_distortion_deg < 1.0e-3)
    assert_true((f.tissot_a - f.tissot_b).abs() < 1.0e-5)
  }
}

///|
test "Equal-area projections preserve areal scale == 1.0 (aea, laea, cea, sinu, eqearth)" {
  let eq_area_specs = [
    "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +ellps=GRS80 +units=m", "+proj=laea +lat_0=52 +lon_0=10 +ellps=GRS80 +units=m",
    "+proj=cea +lat_ts=30 +lon_0=0 +datum=WGS84 +units=m", "+proj=sinu +lon_0=0 +datum=WGS84 +units=m",
    "+proj=eqearth +lon_0=0 +datum=WGS84 +units=m",
  ]
  for i = 0; i < eq_area_specs.length(); i = i + 1 {
    let params = @parser.parse_proj(eq_area_specs[i])
    let f = @distortion.compute_factors(params, 116.3974, 39.9093)
    assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
  }
}

///|
test "UTM 50N central meridian scale factor 0.9996 and meridian convergence" {
  let utm50 = @parser.parse_proj("+proj=utm +zone=50 +datum=WGS84 +units=m")

  // On central meridian (117E): scale == 0.9996, convergence == 0
  let cm = @distortion.compute_factors(utm50, 117.0, 40.0)
  assert_true((cm.meridional_scale - 0.9996).abs() < 1.0e-6)
  assert_true((cm.parallel_scale - 0.9996).abs() < 1.0e-6)
  assert_true(cm.meridian_convergence_deg.abs() < 1.0e-5)

  // At 115E, 40N (2 deg west of CM): convergence ~ (115 - 117) * sin(40) = -1.2856 deg
  // (dx/dphi > 0 when west of CM in northern hemisphere, so magnitude matches 2*sin(40))
  let off = @distortion.compute_factors(utm50, 115.0, 40.0)
  let expected_mag = 2.0 * @math.sin(@types.deg_to_rad(40.0))
  assert_true((off.meridian_convergence_deg.abs() - expected_mag).abs() < 0.01)
}

///|
test "Mercator 60N areal distortion is ~4x and sample_tissot_ellipse closes loop" {
  let merc = @parser.parse_proj(
    "+proj=merc +a=6378137 +b=6378137 +lon_0=0 +units=m",
  )
  let f60 = @distortion.compute_factors(merc, 0.0, 60.0)
  // On sphere, scale at 60N = sec(60) = 2.0, areal scale = 4.0
  assert_true((f60.parallel_scale - 2.0).abs() < 1.0e-4)
  assert_true((f60.areal_scale - 4.0).abs() < 1.0e-3)

  let ring = @distortion.sample_tissot_ellipse(
    merc, 116.3974, 39.9093, 200000.0, 32,
  )
  assert_eq(ring.length(), 33)
  assert_true((ring[0].x - ring[32].x).abs() < 1.0e-6)
  assert_true((ring[0].y - ring[32].y).abs() < 1.0e-6)
}
