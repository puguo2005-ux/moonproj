///|
/// Independent External Golden Reference Tests verified against:
///   - `d3-geo@3.1.2` (BSD-3-Clause)
///   - `d3-geo-projection@4.0.1` (ISC/BSD)
///   - John P. Snyder, USGS Professional Paper 1395 (Public Domain)
/// Radius R = 6378137.0 m (WGS84 equatorial radius), screen-Y negated to cartographic north-up Y.

///|
fn assert_xy_near(
  got : @types.Coord2D,
  exp_x : Double,
  exp_y : Double,
  tol_m : Double,
  label : String,
) -> Unit raise {
  let err = @math.hypot(got.x - exp_x, got.y - exp_y)
  if err >= tol_m {
    fail(
      label +
      " mismatch: got=(" +
      got.x.to_string() +
      ", " +
      got.y.to_string() +
      "), exp=(" +
      exp_x.to_string() +
      ", " +
      exp_y.to_string() +
      "), err=" +
      err.to_string() +
      " m",
    )
  }
}

///|
test "golden vs d3-geo-projection@4.0.1: Winkel Tripel (wintri) < 1e-6 m" {
  let p = @projections.Projection::from_params(@types.ProjParams::new("wintri"))
  let cases = [
    ("Beijing", 116.3974, 39.9093, 9373463.879087204, 4804242.701385321),
    ("Paris", 2.3522, 48.8566, 180884.5477540579, 5438841.520493594),
    ("NewYork", -73.9857, 40.7484, -5984696.717611937, 4675871.655411114),
    ("SaoPaulo", -46.6333, -23.5505, -4096968.816074608, -2656765.5425961833),
    ("Sydney", 151.2093, -33.8688, 12502850.303486727, -4360609.855277857),
    ("CapeTown", 18.4241, -33.9249, 1555201.248321098, -3783855.9603578122),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = cases[i]
    let got = p.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat))
    assert_xy_near(got, ex, ey, 1.0e-6, "wintri:" + name)
  }
}

///|
test "golden vs d3-geo@3.1.2: Natural Earth (natearth) < 1e-6 m" {
  let p = @projections.Projection::from_params(
    @types.ProjParams::new("natearth"),
  )
  let cases = [
    ("Beijing", 116.3974, 39.9093, 10411278.596197171, 4491136.357708763),
    ("Paris", 2.3522, 48.8566, 201104.42279962642, 5482015.617106574),
    ("NewYork", -73.9857, 40.7484, -6593149.287519794, 4585057.780744536),
    ("SaoPaulo", -46.6333, -23.5505, -4402181.178771015, -2646752.287289551),
    ("Sydney", 151.2093, -33.8688, 13851789.336318662, -3811727.487828945),
    ("CapeTown", 18.4241, -33.9249, 1687435.5919487912, -3818055.4131061602),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = cases[i]
    let got = p.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat))
    assert_xy_near(got, ex, ey, 1.0e-6, "natearth:" + name)
  }
}

///|
test "golden vs d3-geo-projection@4.0.1: 6-Lobe Interrupted Goode Homolosine (goode) < 1e-6 m" {
  let p = @projections.Projection::from_params(@types.ProjParams::new("goode"))
  // Covers all 6 lobes and both Sinusoidal (|lat| <= 40.736°) & Mollweide (|lat| > 40.736°) zones
  let cases = [
    ("Beijing", 116.3974, 39.9093, 10716958.717354786, 4442682.953915994),
    ("Paris", 2.3522, 48.8566, 1205459.9097492585, 5416425.392259888),
    ("NewYork", -73.9857, 40.7484, -8937920.098824691, 4536091.0949809905),
    ("SaoPaulo", -46.6333, -23.5505, -5315131.166976853, -2621629.667926989),
    ("Sydney", 151.2093, -33.8688, 16620808.129554061, -3770257.5697792238),
    ("CapeTown", 18.4241, -33.9249, 2080824.636330368, -3776502.5932127265),
    ("CanadaNW", -105.0, 55.0, -11485820.348261913, 6049791.835909121),
    ("SiberiaNE", 100.0, 62.0, 7700497.2009423515, 6728909.007757712),
  ]
  for i = 0; i < cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = cases[i]
    let got = p.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat))
    assert_xy_near(got, ex, ey, 1.0e-6, "goode:" + name)
  }
}

///|
test "golden vs d3-geo-projection@4.0.1: Kavrayskiy VII, Hammer & Aitoff < 1e-6 m" {
  let kav = @projections.Projection::from_params(@types.ProjParams::new("kav7"))
  let kav_cases = [
    ("Beijing", 116.3974, 39.9093, 10360916.167489195, 4442682.953915994),
    ("Paris", 2.3522, 48.8566, 200143.04250973603, 5438691.8338906495),
    ("NewYork", -73.9857, 40.7484, -6561461.485582143, 4536091.138640629),
    ("Sydney", 151.2093, -33.8688, 13781531.121632729, -3770257.5697792238),
  ]
  for i = 0; i < kav_cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = kav_cases[i]
    assert_xy_near(
      kav.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat)),
      ex,
      ey,
      1.0e-6,
      "kav7:" + name,
    )
  }

  let ham = @projections.Projection::from_params(
    @types.ProjParams::new("hammer"),
  )
  let ham_cases = [
    ("Beijing", 116.3974, 39.9093, 9924504.7857059, 4883574.334649873),
    ("Paris", 2.3522, 48.8566, 189213.92613576088, 5275631.1154803885),
    ("NewYork", -73.9857, 40.7484, -6490985.130513042, 4647276.096373833),
    ("Sydney", 151.2093, -33.8688, 13209239.607449299, -4576591.43024032),
  ]
  for i = 0; i < ham_cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = ham_cases[i]
    assert_xy_near(
      ham.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat)),
      ex,
      ey,
      1.0e-6,
      "hammer:" + name,
    )
  }

  let ait = @projections.Projection::from_params(
    @types.ProjParams::new("aitoff"),
  )
  let ait_cases = [
    ("Beijing", 116.3974, 39.9093, 10498054.828798851, 5165802.448854649),
    ("Paris", 2.3522, 48.8566, 195072.94160367135, 5438991.2070965385),
    ("NewYork", -73.9857, 40.7484, -6726160.872547208, 4815652.1721816),
    ("Sydney", 151.2093, -33.8688, 14289771.372816788, -4950962.14077649),
  ]
  for i = 0; i < ait_cases.length(); i = i + 1 {
    let (name, lon, lat, ex, ey) = ait_cases[i]
    assert_xy_near(
      ait.forward(@types.deg_to_rad(lon), @types.deg_to_rad(lat)),
      ex,
      ey,
      1.0e-6,
      "aitoff:" + name,
    )
  }
}

///|
test "golden vs d3-geo@3.1.2: spherical Mollweide, Sinusoidal, Equal Earth & 3-axis oblique Winkel Tripel" {
  let sphere_datum : @types.Datum = {
    name: "Sphere",
    ellipsoid: @types.Ellipsoid::sphere(6378137.0),
    shift: @types.DatumShift::Identity,
  }

  let moll = @projections.Projection::from_params(
    @types.ProjParams::new("moll", datum=sphere_datum),
  )
  assert_xy_near(
    moll.forward(@types.deg_to_rad(116.3974), @types.deg_to_rad(39.9093)),
    9893563.49929356,
    4779258.578677166,
    1.0e-5,
    "moll:Beijing",
  )

  let sinu = @projections.Projection::from_params(
    @types.ProjParams::new("sinu", datum=sphere_datum),
  )
  assert_xy_near(
    sinu.forward(@types.deg_to_rad(116.3974), @types.deg_to_rad(39.9093)),
    9939039.272913333,
    4442682.953915994,
    1.0e-5,
    "sinu_sphere:Beijing",
  )

  let eqe = @projections.Projection::from_params(
    @types.ProjParams::new("eqearth", datum=sphere_datum),
  )
  assert_xy_near(
    eqe.forward(@types.deg_to_rad(116.3974), @types.deg_to_rad(39.9093)),
    9899736.782,
    4930507.194,
    1.0e-2,
    "eqearth_sphere:Beijing",
  )

  // 3-Axis oblique rotated Winkel Tripel vs d3.geoWinkel3().rotate([-105, -35, 20])
  let oblique = @projections.CartoProjection::from_params(
    @types.ProjParams::new("wintri", lon_0=105.0, lat_0=35.0, gamma=20.0),
  )
  assert_xy_near(
    oblique.forward_deg(116.3974, 39.9093),
    579784.1961442943,
    898782.6505267184,
    1.0e-5,
    "oblique_wintri(105,35,20):Beijing",
  )
}

///|
test "golden vs USGS Snyder Professional Paper 1395 published numerical tables" {
  let unit_sphere : @types.Datum = {
    name: "UnitSphere",
    ellipsoid: @types.Ellipsoid::sphere(1.0),
    shift: @types.DatumShift::Identity,
  }

  // Snyder p. 365 — Sinusoidal (Sphere R=1, lon_0=-90°, lon=-75°, lat=-50°)
  // Exact: x = (15° * pi/180) * cos(-50°) = 0.1682814027, y = -50° * pi/180 = -0.8726646260
  // (Snyder 1987 printed 7-digit table rounds intermediate cos(-50°) to 0.1682825)
  let sinu = @projections.Projection::from_params(
    @types.ProjParams::new("sinu", lon_0=-90.0, datum=unit_sphere),
  )
  assert_xy_near(
    sinu.forward(@types.deg_to_rad(-75.0), @types.deg_to_rad(-50.0)),
    0.1682814027,
    -0.872664626,
    1.0e-7,
    "Snyder_p365:sinu",
  )

  // Snyder p. 311 / d3-geo@3.1.2 — Orthographic (Sphere R=1, lon_0=-100°, lat_0=40°, lon=-110°, lat=30°)
  let ortho = @projections.Projection::from_params(
    @types.ProjParams::new("ortho", lon_0=-100.0, lat_0=40.0, datum=unit_sphere),
  )
  assert_xy_near(
    ortho.forward(@types.deg_to_rad(-110.0), @types.deg_to_rad(30.0)),
    -0.15038373318043533,
    -0.1651911034710899,
    1.0e-12,
    "Snyder_p311:ortho",
  )

  // Snyder p. 332 / d3-geo@3.1.2 — Lambert Azimuthal Equal-Area (Sphere R=3, lon_0=-100°, lat_0=40°, lon=-110°, lat=30°)
  let r3_sphere : @types.Datum = {
    name: "SphereR3",
    ellipsoid: @types.Ellipsoid::sphere(3.0),
    shift: @types.DatumShift::Identity,
  }
  let laea = @projections.Projection::from_params(
    @types.ProjParams::new("laea", lon_0=-100.0, lat_0=40.0, datum=r3_sphere),
  )
  assert_xy_near(
    laea.forward(@types.deg_to_rad(-110.0), @types.deg_to_rad(30.0)),
    -0.45402875796337683,
    -0.4987342044873254,
    1.0e-12,
    "Snyder_p332:laea",
  )

  // d3-geo@3.1.2 — Azimuthal Equidistant (Sphere R=3, lon_0=-100°, lat_0=40°, lon=-110°, lat=30°)
  let aeqd = @projections.Projection::from_params(
    @types.ProjParams::new("aeqd", lon_0=-100.0, lat_0=40.0, datum=r3_sphere),
  )
  assert_xy_near(
    aeqd.forward(@types.deg_to_rad(-110.0), @types.deg_to_rad(30.0)),
    -0.4549903823922583,
    -0.4997905142169228,
    1.0e-12,
    "d3_geo:aeqd",
  )

  // d3-geo@3.1.2 — Gnomonic (Sphere R=1, lon_0=-100°, lat_0=40°, lon=-110°, lat=30°)
  let gnom = @projections.Projection::from_params(
    @types.ProjParams::new("gnom", lon_0=-100.0, lat_0=40.0, datum=unit_sphere),
  )
  assert_xy_near(
    gnom.forward(@types.deg_to_rad(-110.0), @types.deg_to_rad(30.0)),
    -0.15428260828689622,
    -0.16947387706309452,
    1.0e-12,
    "d3_geo:gnom",
  )
}

///|
test "golden vs d3-geo-projection@4.0.1: Natural Earth II (natearth2)" {
  let p = @projections.CartoProjection::from_params(
    @types.ProjParams::new("natearth2"),
  )
  // Oracle: d3-geo-projection@4.0.1::geoNaturalEarth2().scale(6378137).translate([0,0])
  assert_xy_near(
    p.forward_deg(116.3974, 39.9093),
    10152085.381386152,
    4490848.585026047,
    1.0e-5,
    "natearth2:Beijing",
  )
  assert_xy_near(
    p.forward_deg(-73.9857, 40.7484),
    -6430169.835296337,
    4584551.278952508,
    1.0e-5,
    "natearth2:NewYork",
  )
  assert_xy_near(
    p.forward_deg(2.3522, 48.8566),
    196334.3558057653,
    5481232.805134574,
    1.0e-5,
    "natearth2:Paris",
  )
  assert_xy_near(
    p.forward_deg(151.2093, -33.8688),
    13491155.05006875,
    -3813735.380881277,
    1.0e-5,
    "natearth2:Sydney",
  )
  assert_xy_near(
    p.forward_deg(-51.7216, 64.1814),
    -3792567.676508446,
    7081836.974198576,
    1.0e-5,
    "natearth2:Nuuk",
  )
}
