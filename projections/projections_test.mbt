///|
fn approx_eq(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() <= tol
}

///|
test "WebMercator EPSG:3857 forward and inverse accuracy" {
  let params = @parser.parse_proj(
    "+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=0 +x_0=0 +y_0=0 +k=1 +units=m +nadgrids=@null +no_defs",
  )
  let proj = @projections.Projection::from_params(params)

  // Beijing Tiananmen (116.3974E, 39.9093N) -> exact PROJ EPSG:3857 reference
  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true(approx_eq(p.x, 12957299.297660982, 1.0e-5))
  assert_true(approx_eq(p.y, 4852770.743167182, 1.0e-5))
  let back = proj.inverse_deg(p.x, p.y)
  assert_true(approx_eq(back.x, 116.3974, 1.0e-10))
  assert_true(approx_eq(back.y, 39.9093, 1.0e-10))

  // Southern hemisphere: Sydney (151.2093E, -33.8688S)
  let syd = proj.forward_deg(151.2093, -33.8688)
  assert_true(syd.x > 16800000.0 && syd.y < -4000000.0)
  let syd_back = proj.inverse_deg(syd.x, syd.y)
  assert_true(approx_eq(syd_back.x, 151.2093, 1.0e-10))
  assert_true(approx_eq(syd_back.y, -33.8688, 1.0e-10))
}

///|
test "Ellipsoidal Mercator EPSG:3395 forward, lat_ts, and round-trip" {
  let params = @parser.parse_proj(
    "+proj=merc +lon_0=0 +k=1 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs",
  )
  let proj = @projections.Projection::from_params(params)

  // Ellipsoidal Mercator differs from WebMercator in y by ~27.4 km at 40N
  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true(approx_eq(p.x, 12957299.297660982, 1.0e-5))
  assert_true(approx_eq(p.y, 4825351.8172357725, 1.0e-5))
  let back = proj.inverse_deg(p.x, p.y)
  assert_true(approx_eq(back.x, 116.3974, 1.0e-10))
  assert_true(approx_eq(back.y, 39.9093, 1.0e-10))

  // Mercator with +lat_ts=30
  let p_ts = @projections.Projection::from_params(
    @parser.parse_proj("+proj=merc +lat_ts=30 +datum=WGS84 +units=m"),
  )
  let q = p_ts.forward_deg(120.0, 30.0)
  let q_back = p_ts.inverse_deg(q.x, q.y)
  assert_true(approx_eq(q_back.x, 120.0, 1.0e-10))
  assert_true(approx_eq(q_back.y, 30.0, 1.0e-10))
}

///|
test "Mercator rejects pole latitude" {
  let proj = @projections.Projection::from_params(
    @parser.parse_proj("+proj=merc +datum=WGS84"),
  )
  let rejected = try {
    let _ = proj.forward_deg(0.0, 90.0)
    false
  } catch {
    @types.ProjError::OutOfDomain(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
test "Equirectangular EPSG:4087 forward and inverse" {
  let params = @parser.parse_proj(
    "+proj=eqc +lat_ts=0 +lat_0=0 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m",
  )
  let proj = @projections.Projection::from_params(params)
  let p = proj.forward_deg(116.3974, 39.9093)
  assert_true(approx_eq(p.x, 12957299.297660982, 1.0e-5))
  assert_true(approx_eq(p.y, 4442682.953915994, 1.0e-5))
  let back = proj.inverse_deg(p.x, p.y)
  assert_true(approx_eq(back.x, 116.3974, 1.0e-10))
  assert_true(approx_eq(back.y, 39.9093, 1.0e-10))
}

///|
test "LongLat wraps longitude unless +over is set" {
  let p_wrap = @projections.Projection::from_params(
    @parser.parse_proj("+proj=longlat +datum=WGS84"),
  )
  let w = p_wrap.forward_deg(190.0, 20.0)
  assert_true(approx_eq(w.x, -170.0, 1.0e-10))
  assert_true(approx_eq(w.y, 20.0, 1.0e-10))

  let p_over = @projections.Projection::from_params(
    @parser.parse_proj("+proj=longlat +datum=WGS84 +over"),
  )
  let o = p_over.forward_deg(190.0, 20.0)
  assert_true(approx_eq(o.x, 190.0, 1.0e-10))
}
