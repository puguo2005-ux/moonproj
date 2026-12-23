///|
test "LAEA Europe EPSG:3035 (Paris) and Polar LAEA accuracy" {
  let laea_eu = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=laea +lat_0=52 +lon_0=10 +x_0=4321000 +y_0=3210000 +ellps=GRS80 +units=m",
    ),
  )
  let paris = laea_eu.forward_deg(2.3522, 48.8566)
  assert_true((paris.x - 3760771.864838).abs() < 1.0e-4)
  assert_true((paris.y - 2889484.801901).abs() < 1.0e-4)
  let back = laea_eu.inverse_deg(paris.x, paris.y)
  assert_true((back.x - 2.3522).abs() < 1.0e-10)
  assert_true((back.y - 48.8566).abs() < 1.0e-10)

  // North & South polar LAEA round-trip
  let np = @projections.Projection::from_params(
    @parser.parse_proj("+proj=laea +lat_0=90 +lon_0=-40 +datum=WGS84 +units=m"),
  )
  let p_np = np.forward_deg(15.0, 78.22)
  let b_np = np.inverse_deg(p_np.x, p_np.y)
  assert_true((b_np.x - 15.0).abs() < 1.0e-10)
  assert_true((b_np.y - 78.22).abs() < 1.0e-10)

  let sp = @projections.Projection::from_params(
    @parser.parse_proj("+proj=laea +lat_0=-90 +lon_0=0 +datum=WGS84 +units=m"),
  )
  let p_sp = sp.forward_deg(166.6863, -77.8419)
  let b_sp = sp.inverse_deg(p_sp.x, p_sp.y)
  assert_true((b_sp.x - 166.6863).abs() < 1.0e-10)
  assert_true((b_sp.y - -77.8419).abs() < 1.0e-10)
}

///|
test "Polar Stereographic EPSG:3413 (Nuuk), EPSG:3031 (McMurdo), UPS, and Oblique" {
  let arctic = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=stere +lat_0=90 +lat_ts=70 +lon_0=-45 +x_0=0 +y_0=0 +datum=WGS84 +units=m",
    ),
  )
  let nuuk = arctic.forward_deg(-51.7216, 64.1814)
  assert_true((nuuk.x - -332789.287645).abs() < 1.0e-4)
  assert_true((nuuk.y - -2823712.946396).abs() < 1.0e-4)
  let nuuk_back = arctic.inverse_deg(nuuk.x, nuuk.y)
  assert_true((nuuk_back.x - -51.7216).abs() < 1.0e-10)
  assert_true((nuuk_back.y - 64.1814).abs() < 1.0e-10)

  let antarctic = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=stere +lat_0=-90 +lat_ts=-71 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m",
    ),
  )
  let mcmurdo = antarctic.forward_deg(166.6863, -77.8419)
  assert_true((mcmurdo.x - 305305.260188).abs() < 1.0e-4)
  assert_true((mcmurdo.y - -1290154.136742).abs() < 1.0e-4)
  let mc_back = antarctic.inverse_deg(mcmurdo.x, mcmurdo.y)
  assert_true((mc_back.x - 166.6863).abs() < 1.0e-10)
  assert_true((mc_back.y - -77.8419).abs() < 1.0e-10)

  // Oblique stereographic round-trip
  let oblique = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=stere +lat_0=52.156 +lon_0=5.387 +k=0.9999079 +x_0=155000 +y_0=463000 +datum=WGS84 +units=m",
    ),
  )
  let ams = oblique.forward_deg(4.9041, 52.3676)
  let ams_back = oblique.inverse_deg(ams.x, ams.y)
  assert_true((ams_back.x - 4.9041).abs() < 1.0e-10)
  assert_true((ams_back.y - 52.3676).abs() < 1.0e-10)
}

///|
test "AEQD, Orthographic (globe front/back hemisphere), and Gnomonic" {
  // AEQD centered on Beijing -> Shanghai round-trip + true great-circle radial distance
  let aeqd = @projections.Projection::from_params(
    @parser.parse_proj("+proj=aeqd +lat_0=39.9093 +lon_0=116.3974 +datum=WGS84"),
  )
  let sh = aeqd.forward_deg(121.4737, 31.2304)
  let dist_km = (sh.x * sh.x + sh.y * sh.y).sqrt() / 1000.0
  assert_true(dist_km > 1060.0 && dist_km < 1075.0)
  let sh_back = aeqd.inverse_deg(sh.x, sh.y)
  assert_true((sh_back.x - 121.4737).abs() < 1.0e-10)
  assert_true((sh_back.y - 31.2304).abs() < 1.0e-10)

  // Orthographic centered on Beijing (116.4E, 39.9N): Shanghai visible, Buenos Aires (-58.4W, -34.6S) hidden
  let ortho = @projections.Projection::from_params(
    @parser.parse_proj(
      "+proj=ortho +lat_0=39.9093 +lon_0=116.3974 +datum=WGS84",
    ),
  )
  let vis = ortho.forward_deg(121.4737, 31.2304)
  let vis_back = ortho.inverse_deg(vis.x, vis.y)
  assert_true((vis_back.x - 121.4737).abs() < 1.0e-10)
  assert_true((vis_back.y - 31.2304).abs() < 1.0e-10)

  let hidden = try {
    let _ = ortho.forward_deg(-58.3816, -34.6037)
    false
  } catch {
    @types.ProjError::OutOfDomain(_) => true
    _ => false
  }
  assert_true(hidden)

  // Gnomonic centered on Beijing
  let gnom = @projections.Projection::from_params(
    @parser.parse_proj("+proj=gnom +lat_0=39.9093 +lon_0=116.3974 +datum=WGS84"),
  )
  let gn = gnom.forward_deg(121.4737, 31.2304)
  let gn_back = gnom.inverse_deg(gn.x, gn.y)
  assert_true((gn_back.x - 121.4737).abs() < 1.0e-10)
  assert_true((gn_back.y - 31.2304).abs() < 1.0e-10)
}
