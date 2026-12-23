///|
/// Golden verification suite across all 21 projections: forward/inverse precision,
/// domain boundaries, and cartographic distortion invariants.
fn check_roundtrip(
  proj_str : String,
  lon : Double,
  lat : Double,
  tol : Double,
) -> Unit raise {
  let params = @parser.parse_proj(proj_str)
  let proj = @projections.Projection::from_params(params)
  let xy = proj.forward_deg(lon, lat)
  let back = proj.inverse_deg(xy.x, xy.y)
  assert_true((back.x - lon).abs() < tol)
  assert_true((back.y - lat).abs() < tol)
}

///|
test "golden proj 01: longlat wrap and identity" {
  check_roundtrip("+proj=longlat +datum=WGS84", 116.3974, 39.9093, 1.0e-12)
}

///|
test "golden proj 02: webmerc (EPSG:3857) global points" {
  let s = "+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=0 +nadgrids=@null +units=m"
  check_roundtrip(s, 0.0, 0.0, 1.0e-11)
  check_roundtrip(s, -179.5, 85.0, 1.0e-10)
  check_roundtrip(s, 179.5, -85.0, 1.0e-10)
}

///|
test "golden proj 03: ellipsoidal merc (EPSG:3395) and conformality" {
  let s = "+proj=merc +lon_0=0 +k=1 +datum=WGS84 +units=m"
  check_roundtrip(s, 121.4737, 31.2304, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 121.4737, 31.2304)
  assert_true(f.max_angular_distortion_deg < 1.0e-3)
}

///|
test "golden proj 04: merc with +lat_ts=45" {
  let s = "+proj=merc +lat_ts=45 +lon_0=10 +datum=WGS84 +units=m"
  check_roundtrip(s, 15.0, 45.0, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 15.0, 45.0)
  assert_true((f.parallel_scale - 1.0).abs() < 1.0e-5)
}

///|
test "golden proj 05: eqc (EPSG:4087) with lat_ts=30" {
  check_roundtrip(
    "+proj=eqc +lat_ts=30 +lat_0=0 +lon_0=105 +datum=WGS84 +units=m", 116.3974, 39.9093,
    1.0e-11,
  )
}

///|
test "golden proj 06: tmerc / UTM 1N antimeridian west" {
  check_roundtrip(
    "+proj=utm +zone=1 +datum=WGS84 +units=m", -177.0, 20.0, 1.0e-10,
  )
}

///|
test "golden proj 07: tmerc / UTM 60N antimeridian east" {
  check_roundtrip(
    "+proj=utm +zone=60 +datum=WGS84 +units=m", 177.0, 52.0, 1.0e-10,
  )
}

///|
test "golden proj 08: tmerc / UTM 18N New York" {
  check_roundtrip(
    "+proj=utm +zone=18 +datum=WGS84 +units=m", -73.9857, 40.7484, 1.0e-10,
  )
}

///|
test "golden proj 09: tmerc / UTM 31N Paris" {
  check_roundtrip(
    "+proj=utm +zone=31 +datum=WGS84 +units=m", 2.3522, 48.8566, 1.0e-10,
  )
}

///|
test "golden proj 10: tmerc / UTM 54N Tokyo" {
  check_roundtrip(
    "+proj=utm +zone=54 +datum=WGS84 +units=m", 139.6917, 35.6895, 1.0e-10,
  )
}

///|
test "golden proj 11: tmerc / UTM 36S Johannesburg" {
  check_roundtrip(
    "+proj=utm +zone=36 +south +datum=WGS84 +units=m", 28.0473, -26.2041, 1.0e-10,
  )
}

///|
test "golden proj 12: tmerc / UTM 21S Buenos Aires" {
  check_roundtrip(
    "+proj=utm +zone=21 +south +datum=WGS84 +units=m", -58.3816, -34.6037, 1.0e-10,
  )
}

///|
test "golden proj 13: lcc 2SP China" {
  let s = "+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +datum=WGS84 +units=m"
  check_roundtrip(s, 104.0668, 30.5728, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 104.0668, 25.0)
  assert_true((f.parallel_scale - 1.0).abs() < 1.0e-5)
  assert_true(f.max_angular_distortion_deg < 1.0e-3)
}

///|
test "golden proj 14: lcc 1SP France" {
  check_roundtrip(
    "+proj=lcc +lat_1=46.8 +lat_0=46.8 +lon_0=2.3372 +k_0=0.99987742 +datum=WGS84 +units=m",
    2.3522, 48.8566, 1.0e-10,
  )
}

///|
test "golden proj 15: lcc Southern Hemisphere Australia" {
  check_roundtrip(
    "+proj=lcc +lat_1=-18 +lat_2=-36 +lat_0=0 +lon_0=134 +datum=WGS84 +units=m",
    144.9631, -37.8136, 1.0e-10,
  )
}

///|
test "golden proj 16: aea China equal-area invariant" {
  let s = "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +ellps=GRS80 +units=m"
  check_roundtrip(s, 87.6168, 43.8256, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 87.6168, 43.8256)
  assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
}

///|
test "golden proj 17: aea CONUS EPSG:5070 San Francisco" {
  check_roundtrip(
    "+proj=aea +lat_0=23 +lon_0=-96 +lat_1=29.5 +lat_2=45.5 +datum=NAD83 +units=m",
    -122.4194, 37.7749, 1.0e-10,
  )
}

///|
test "golden proj 18: aea Southern Hemisphere Brazil" {
  check_roundtrip(
    "+proj=aea +lat_0=-32 +lon_0=-60 +lat_1=-5 +lat_2=-42 +ellps=GRS80 +units=m",
    -46.6333, -23.5505, 1.0e-10,
  )
}

///|
test "golden proj 19: laea Europe EPSG:3035 Berlin & equal-area invariant" {
  let s = "+proj=laea +lat_0=52 +lon_0=10 +x_0=4321000 +y_0=3210000 +ellps=GRS80 +units=m"
  check_roundtrip(s, 13.405, 52.52, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 13.405, 52.52)
  assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
}

///|
test "golden proj 20: laea North Pole Svalbard" {
  check_roundtrip(
    "+proj=laea +lat_0=90 +lon_0=0 +datum=WGS84 +units=m", 15.635, 78.2232, 1.0e-10,
  )
}

///|
test "golden proj 21: laea South Pole Antarctica" {
  check_roundtrip(
    "+proj=laea +lat_0=-90 +lon_0=0 +datum=WGS84 +units=m", -60.0, -75.0, 1.0e-10,
  )
}

///|
test "golden proj 22: laea Equatorial aspect" {
  check_roundtrip(
    "+proj=laea +lat_0=0 +lon_0=100 +datum=WGS84 +units=m", 103.8198, 1.3521, 1.0e-10,
  )
}

///|
test "golden proj 23: stere Arctic EPSG:3413 & conformality" {
  let s = "+proj=stere +lat_0=90 +lat_ts=70 +lon_0=-45 +datum=WGS84 +units=m"
  check_roundtrip(s, -51.7216, 64.1814, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), -51.7216, 64.1814)
  assert_true(f.max_angular_distortion_deg < 1.0e-3)
}

///|
test "golden proj 24: stere Antarctic EPSG:3031" {
  check_roundtrip(
    "+proj=stere +lat_0=-90 +lat_ts=-71 +lon_0=0 +datum=WGS84 +units=m", 166.6863,
    -77.8419, 1.0e-10,
  )
}

///|
test "golden proj 25: stere UPS North (k=0.994)" {
  check_roundtrip(
    "+proj=stere +lat_0=90 +lon_0=0 +k=0.994 +x_0=2000000 +y_0=2000000 +datum=WGS84 +units=m",
    30.0, 85.0, 1.0e-10,
  )
}

///|
test "golden proj 26: stere Oblique Netherlands" {
  check_roundtrip(
    "+proj=stere +lat_0=52.15616 +lon_0=5.38764 +k=0.9999079 +x_0=155000 +y_0=463000 +ellps=bessel +units=m",
    4.9041, 52.3676, 1.0e-10,
  )
}

///|
test "golden proj 27: aeqd centered on Beijing -> Tokyo" {
  check_roundtrip(
    "+proj=aeqd +lat_0=39.9093 +lon_0=116.3974 +datum=WGS84 +units=m", 139.6917,
    35.6895, 1.0e-10,
  )
}

///|
test "golden proj 28: aeqd centered on North Pole" {
  check_roundtrip(
    "+proj=aeqd +lat_0=90 +lon_0=0 +datum=WGS84 +units=m", 116.3974, 39.9093, 1.0e-10,
  )
}

///|
test "golden proj 29: ortho globe front hemisphere visible" {
  check_roundtrip(
    "+proj=ortho +lat_0=35 +lon_0=105 +datum=WGS84 +units=m", 116.3974, 39.9093,
    1.0e-10,
  )
}

///|
test "golden proj 30: ortho globe southern hemisphere view" {
  check_roundtrip(
    "+proj=ortho +lat_0=-30 +lon_0=140 +datum=WGS84 +units=m", 151.2093, -33.8688,
    1.0e-10,
  )
}

///|
test "golden proj 31: gnom centered on London -> Paris" {
  check_roundtrip(
    "+proj=gnom +lat_0=51.5074 +lon_0=-0.1276 +datum=WGS84 +units=m", 2.3522, 48.8566,
    1.0e-10,
  )
}

///|
test "golden proj 32: gnom rejects >90 deg separation" {
  let p = @projections.Projection::from_params(
    @parser.parse_proj("+proj=gnom +lat_0=40 +lon_0=116 +datum=WGS84"),
  )
  let rejected = try {
    let _ = p.forward_deg(-64.0, -40.0)
    false
  } catch {
    @types.ProjError::OutOfDomain(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
test "golden proj 33: cea Behrmann (+lat_ts=30) equal-area" {
  let s = "+proj=cea +lat_ts=30 +lon_0=0 +datum=WGS84 +units=m"
  check_roundtrip(s, 116.3974, 39.9093, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 116.3974, 39.9093)
  assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
}

///|
test "golden proj 34: cea Gall-Peters (+lat_ts=45)" {
  check_roundtrip(
    "+proj=cea +lat_ts=45 +lon_0=0 +datum=WGS84 +units=m", -73.9857, 40.7484, 1.0e-10,
  )
}

///|
test "golden proj 35: cass Cassini-Soldner round-trip" {
  check_roundtrip(
    "+proj=cass +lat_0=39 +lon_0=116 +datum=WGS84 +units=m", 116.8, 40.2, 1.0e-8,
  )
}

///|
test "golden proj 36: eqdc Equidistant Conic 2SP China" {
  check_roundtrip(
    "+proj=eqdc +lat_0=0 +lon_0=105 +lat_1=25 +lat_2=47 +datum=WGS84 +units=m", 116.3974,
    39.9093, 1.0e-10,
  )
}

///|
test "golden proj 37: eqdc Equidistant Conic Southern Hemisphere" {
  check_roundtrip(
    "+proj=eqdc +lat_0=-25 +lon_0=135 +lat_1=-18 +lat_2=-36 +datum=WGS84 +units=m",
    151.2093, -33.8688, 1.0e-10,
  )
}

///|
test "golden proj 38: poly American Polyconic" {
  check_roundtrip(
    "+proj=poly +lat_0=35 +lon_0=115 +datum=WGS84 +units=m", 118.0, 39.0, 1.0e-10,
  )
}

///|
test "golden proj 39: sinu MODIS global equal-area" {
  let s = "+proj=sinu +lon_0=0 +datum=WGS84 +units=m"
  check_roundtrip(s, 116.3974, 39.9093, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 116.3974, 39.9093)
  assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
}

///|
test "golden proj 40: moll Mollweide global" {
  check_roundtrip(
    "+proj=moll +lon_0=0 +datum=WGS84 +units=m", -73.9857, 40.7484, 1.0e-9,
  )
  check_roundtrip(
    "+proj=moll +lon_0=110 +datum=WGS84 +units=m", 151.2093, -33.8688, 1.0e-9,
  )
}

///|
test "golden proj 41: eck4 Eckert IV global" {
  check_roundtrip(
    "+proj=eck4 +lon_0=0 +datum=WGS84 +units=m", 116.3974, 39.9093, 1.0e-9,
  )
  check_roundtrip(
    "+proj=eck4 +lon_0=0 +datum=WGS84 +units=m", -58.3816, -34.6037, 1.0e-9,
  )
}

///|
test "golden proj 42: eqearth Equal Earth (EPSG:8857) equal-area" {
  let s = "+proj=eqearth +lon_0=0 +datum=WGS84 +units=m"
  check_roundtrip(s, 116.3974, 39.9093, 1.0e-10)
  check_roundtrip(s, -122.4194, -54.8, 1.0e-10)
  let f = @distortion.compute_factors(@parser.parse_proj(s), 116.3974, 39.9093)
  assert_true((f.areal_scale - 1.0).abs() < 1.0e-4)
}

///|
test "golden proj 43: robin Robinson global" {
  check_roundtrip(
    "+proj=robin +lon_0=0 +datum=WGS84 +units=m", 116.3974, 39.9093, 1.0e-8,
  )
  check_roundtrip(
    "+proj=robin +lon_0=0 +datum=WGS84 +units=m", -73.9857, -45.0, 1.0e-8,
  )
}

///|
test "golden proj 44: vandg Van der Grinten global" {
  check_roundtrip(
    "+proj=vandg +lon_0=0 +datum=WGS84 +units=m", 116.3974, 39.9093, 1.0e-9,
  )
  check_roundtrip(
    "+proj=vandg +lon_0=0 +datum=WGS84 +units=m", 0.0, 45.0, 1.0e-9,
  )
}

///|
test "golden proj 45: unit conversions km, ft, us-ft in projection pipeline" {
  check_roundtrip(
    "+proj=utm +zone=50 +datum=WGS84 +units=km", 116.3974, 39.9093, 1.0e-10,
  )
  check_roundtrip(
    "+proj=utm +zone=18 +datum=WGS84 +units=ft", -73.9857, 40.7484, 1.0e-10,
  )
  check_roundtrip(
    "+proj=utm +zone=18 +datum=WGS84 +units=us-ft", -73.9857, 40.7484, 1.0e-10,
  )
}
