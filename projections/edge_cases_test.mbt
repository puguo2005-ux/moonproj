///|
test "direct Projection API rejects NaN, Inf, non-positive to_meter/k_0, and opposite conic parallels" {
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0

  // Non-positive or non-finite to_meter / k_0 / lon_0 rejected at construction
  let bad_tm : Bool = try {
    let _ = @projections.Projection::from_params(
      @types.ProjParams::new("wintri", to_meter=0.0),
    )
    false
  } catch {
    _ => true
  }
  assert_true(bad_tm)

  let bad_k0 : Bool = try {
    let _ = @projections.Projection::from_params(
      @types.ProjParams::new("merc", k_0=-1.0),
    )
    false
  } catch {
    _ => true
  }
  assert_true(bad_k0)

  let bad_lcc : Bool = try {
    let _ = @projections.Projection::from_params(
      @types.ProjParams::new("lcc", lat_1=-30.0, lat_2=30.0),
    )
    false
  } catch {
    _ => true
  }
  assert_true(bad_lcc)

  // Direct Projection::forward / inverse reject NaN & Inf
  let p = @projections.Projection::from_params(
    @types.ProjParams::new("eqearth"),
  )
  let bad_fwd : Bool = try {
    let _ = p.forward(nan, 0.5)
    false
  } catch {
    _ => true
  }
  let bad_inv : Bool = try {
    let _ = p.inverse(inf, 0.0)
    false
  } catch {
    _ => true
  }
  assert_true(bad_fwd)
  assert_true(bad_inv)
}

///|
test "pseudocylindrical inverses reject out-of-globe X and handle extreme poles without NaN" {
  let ids = ["sinu", "moll", "eck4", "eqearth", "natearth", "natearth2"]
  for i = 0; i < ids.length(); i = i + 1 {
    let p = @projections.Projection::from_params(@types.ProjParams::new(ids[i]))
    // Far outside the globe horizontally (x = 40,000 km) must raise OutOfDomain
    let rejected : Bool = try {
      let _ = p.inverse(4.0e7, 0.0)
      false
    } catch {
      _ => true
    }
    assert_true(rejected)

    // Extreme near-pole & exact-pole forward projections must remain finite
    let poles = [-89.9999, -90.0, 89.9999, 90.0]
    for k = 0; k < poles.length(); k = k + 1 {
      let xy = p.forward(@types.deg_to_rad(45.0), @types.deg_to_rad(poles[k]))
      assert_true(
        !xy.x.is_nan() && !xy.y.is_nan() && !xy.x.is_inf() && !xy.y.is_inf(),
      )
    }
  }
}
