///|
test "new thematic & interrupted projections round-trip cleanly across continents" {
  let ids = ["natearth", "wintri", "kav7", "hammer", "aitoff", "goode"]
  let cities = [
    (116.3974, 39.9093), // Beijing
    (2.3522, 48.8566), // Paris
    (-73.9857, 40.7484), // New York
    (-46.6333, -23.5505), // Sao Paulo
    (151.2093, -33.8688), // Sydney
    (18.4241, -33.9249), // Cape Town
    (-105.0, 55.0), // Canada (North-West Goode lobe + Mollweide zone)
    (100.0, 62.0), // Siberia (North-East Goode lobe + Mollweide zone)
  ]
  for i = 0; i < ids.length(); i = i + 1 {
    let p = @projections.Projection::from_params(@types.ProjParams::new(ids[i]))
    for c = 0; c < cities.length(); c = c + 1 {
      let (lon, lat) = cities[c]
      let xy = p.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat))
      assert_true(!xy.x.is_nan() && !xy.y.is_nan())
      let back = p.inverse(xy.x, xy.y)
      let blon = @types.rad_to_deg(back.x)
      let blat = @types.rad_to_deg(back.y)
      assert_true(@types.wrap_lon_deg(blon - lon).abs() < 1.0e-5)
      assert_true((blat - lat).abs() < 1.0e-5)
    }
  }
}

///|
test "CartoProjection 3-axis oblique rotation works across thematic projections" {
  let cfg = @types.ProjParams::new(
    "eqearth",
    lon_0=105.0,
    lat_0=32.0,
    gamma=25.0,
  )
  let cp = @projections.CartoProjection::from_params(cfg)
  let c = cp.forward_deg(105.0, 32.0)
  assert_true(c.x.abs() < 1.0e-3 && c.y.abs() < 1.0e-3)

  let bj = cp.forward_deg(116.3974, 39.9093)
  let back = cp.inverse_deg(bj.x, bj.y)
  assert_true(@types.wrap_lon_deg(back.x - 116.3974).abs() < 1.0e-6)
  assert_true((back.y - 39.9093).abs() < 1.0e-6)
}

///|
test "all 27 projections round-trip Beijing cleanly" {
  let ids = [
    "eqearth", "natearth", "wintri", "kav7", "robin", "moll", "eck4", "sinu", "hammer",
    "aitoff", "vandg", "goode", "ortho", "laea", "stere", "aeqd", "gnom", "aea",
    "lcc", "eqdc", "poly", "cea", "eqc", "merc", "tmerc", "cass", "longlat",
  ]
  for i = 0; i < ids.length(); i = i + 1 {
    let id = ids[i]
    let cfg = @types.ProjParams::new(
      id,
      lon_0=105.0,
      lat_0=35.0,
      lat_1=25.0,
      lat_2=47.0,
      lat_ts=30.0,
    )
    let p = @projections.Projection::from_params(cfg)
    let xy = p.forward(@types.deg_to_rad(116.3974), @types.deg_to_rad(39.9093))
    let back = p.inverse(xy.x, xy.y)
    let tol = if id == "robin" {
      1.0e-3
    } else if id == "cass" {
      1.0e-4
    } else {
      1.0e-5
    }
    let dlon = @types.wrap_lon_deg(@types.rad_to_deg(back.x) - 116.3974).abs()
    let dlat = (@types.rad_to_deg(back.y) - 39.9093).abs()
    if dlon >= tol || dlat >= tol {
      fail(
        "projection " +
        id +
        " failed roundtrip: dlon=" +
        dlon.to_string() +
        ", dlat=" +
        dlat.to_string(),
      )
    }
  }
}

///|
test "CartoProjection rejects NaN/Inf and Goode rejects ocean interruption cuts" {
  let cp = @projections.CartoProjection::from_params(
    @types.ProjParams::new("wintri", lon_0=105.0, lat_0=15.0, gamma=20.0),
  )
  let nan = 0.0 / 0.0
  let r_nan : Result[@types.Coord2D, @types.ProjError] = Ok(
    cp.forward_deg(nan, 30.0),
  ) catch {
    e => Err(e)
  }
  assert_true(r_nan is Err(_))

  let goode = @projections.GoodeHomolosineProj::from_params(
    @types.ProjParams::new("goode"),
  )
  // High-latitude point inside North Atlantic ocean cut between NW & NE lobes must raise OutOfDomain
  let cut_res : Result[@types.Coord2D, @types.ProjError] = Ok(
    goode.inverse(
      -40.0 * @types.DEG_TO_RAD * 6378137.0,
      80.0 * @types.DEG_TO_RAD * 6378137.0,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(cut_res is Err(_))
}
