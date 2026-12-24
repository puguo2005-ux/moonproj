///|
test "conformal projections have zero angular distortion" {
  let merc = @types.ProjParams::new("merc", lon_0=0.0)
  let f = @distortion.compute_factors(merc, 116.4, 39.9)
  assert_true(f.max_angular_distortion_deg < 0.05)
  assert_true((f.meridional_scale - f.parallel_scale).abs() < 1.0e-3)

  let stere = @types.ProjParams::new("stere", lon_0=0.0, lat_0=90.0)
  let fs = @distortion.compute_factors(stere, 45.0, 60.0)
  assert_true(fs.max_angular_distortion_deg < 0.05)
}

///|
test "equal-area thematic & interrupted projections conserve area" {
  let ids = ["eqearth", "hammer", "moll", "eck4", "sinu", "goode", "laea"]
  for i = 0; i < ids.length(); i = i + 1 {
    let p = @types.ProjParams::new(ids[i], lon_0=0.0)
    let f = @distortion.compute_factors(p, 20.0, 30.0)
    assert_true((f.areal_scale - 1.0).abs() < 0.02)
  }
}

///|
test "3-axis oblique rotated projection distortion factors work cleanly" {
  let p = @types.ProjParams::new("eqearth", lon_0=105.0, lat_0=35.0, gamma=25.0)
  let f = @distortion.compute_factors(p, 116.4, 39.9)
  assert_true((f.areal_scale - 1.0).abs() < 0.02)
  let ring = @distortion.sample_tissot_ellipse(p, 116.4, 39.9, 500000.0, 24)
  assert_eq(ring.length(), 25)
}

///|
test "Airy-Kavrayskiy regional audit ranks global & China projections accurately" {
  let global_rank = @distortion.rank_projections_for_region(
    -175.0,
    -75.0,
    175.0,
    75.0,
    step_deg=20.0,
    priority="balanced",
  )
  assert_true(global_rank.length() >= 15)
  assert_true(global_rank[0].airy_kavrayskiy_rms < 0.45)
  assert_true(global_rank[0].score > 50.0)
  let mut merc_rms = 0.0
  for i = 0; i < global_rank.length(); i = i + 1 {
    if global_rank[i].proj_id == "merc" {
      merc_rms = global_rank[i].airy_kavrayskiy_rms
    }
  }
  assert_true(global_rank[0].airy_kavrayskiy_rms < merc_rms)

  let china_rank = @distortion.rank_projections_for_region(
    73.0,
    18.0,
    135.0,
    54.0,
    step_deg=8.0,
    priority="balanced",
  )
  assert_true(china_rank[0].airy_kavrayskiy_rms < 0.06)
  assert_true(china_rank[0].score > 90.0)
}

///|
test "Airy-Kavrayskiy priority modes select equal-area and conformal winners appropriately" {
  let ea_rank = @distortion.rank_projections_for_region(
    -170.0,
    -70.0,
    170.0,
    70.0,
    step_deg=24.0,
    priority="equal-area",
  )
  assert_true(ea_rank[0].rms_area_log2 < 0.05)

  let conf_rank = @distortion.rank_projections_for_region(
    73.0,
    18.0,
    135.0,
    54.0,
    step_deg=10.0,
    priority="conformal",
  )
  assert_true(conf_rank[0].rms_angular_deg < 0.2)
}
