///|
test "Natural Earth II (natearth2) roundtrip accuracy and domain guards" {
  let p = @projections.CartoProjection::from_params(
    @types.ProjParams::new("natearth2", lon_0=105.0),
  )
  let cities = [
    (116.3974, 39.9093),
    (-73.9857, 40.7484),
    (2.3522, 48.8566),
    (151.2093, -33.8688),
    (-51.7216, 64.1814),
    (0.0, 0.0),
  ]
  for i = 0; i < cities.length(); i = i + 1 {
    let (lo, la) = cities[i]
    let xy = p.forward_deg(lo, la)
    let back = p.inverse_deg(xy.x, xy.y)
    assert_true((back.x - lo).abs() < 1.0e-8)
    assert_true((back.y - la).abs() < 1.0e-8)
  }
  // Out-of-domain y must error cleanly
  let ood : Bool = try {
    let _ = p.inverse_deg(0.0, 2.0e7)
    false
  } catch {
    _ => true
  }
  assert_true(ood)
}

///|
test "Spilhaus World Ocean projection exact forward/inverse roundtrip across both hemispheres" {
  let p = @projections.CartoProjection::from_params(
    @types.ProjParams::new("spilhaus"),
  )
  let pts = [
    (0.0, -85.0), // Southern Ocean / Antarctica (front hemisphere)
    (75.0, -30.0), // Indian Ocean (front hemisphere)
    (-160.0, 0.0), // Central Pacific
    (-30.0, 0.0), // Central Atlantic
    (116.3974, 39.9093), // Beijing (back hemisphere)
    (-73.9857, 40.7484), // New York (back hemisphere)
    (2.3522, 48.8566), // Paris (back hemisphere)
    (151.2093, -33.8688), // Sydney (front hemisphere)
    (-169.0, 66.0), // Bering Strait (back hemisphere)
  ]
  let half_side = 6378137.0 * 1.8540746773013719 * 2.0.sqrt()
  for i = 0; i < pts.length(); i = i + 1 {
    let (lo, la) = pts[i]
    let xy = p.forward_deg(lo, la)
    assert_true(xy.x.abs() <= half_side + 1.0)
    assert_true(xy.y.abs() <= half_side + 1.0)
    let back = p.inverse_deg(xy.x, xy.y)
    assert_true((back.x - lo).abs() < 1.0e-6)
    assert_true((back.y - la).abs() < 1.0e-6)
  }
  // Out-of-square inverse must raise OutOfDomain
  let ood : Bool = try {
    let _ = p.inverse_deg(half_side * 1.2, 0.0)
    false
  } catch {
    _ => true
  }
  assert_true(ood)
}
