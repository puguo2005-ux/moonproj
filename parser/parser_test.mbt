///|
fn approx_eq(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() <= tol
}

///|
test "parse WGS84 longlat PROJ string" {
  let p = @parser.parse_proj("+proj=longlat +datum=WGS84 +no_defs")
  assert_eq(p.proj, "longlat")
  assert_eq(p.datum.name, "WGS84")
  assert_eq(p.datum.ellipsoid.a, 6378137.0)
  assert_eq(p.no_defs, true)
  assert_eq(p.to_meter, 1.0)
}

///|
test "parse WebMercator EPSG:3857 PROJ string" {
  let p = @parser.parse_proj(
    "+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=0 +x_0=0 +y_0=0 +k=1 +units=m +nadgrids=@null +wktext +no_defs",
  )
  assert_eq(p.proj, "merc")
  assert_eq(p.datum.ellipsoid.a, 6378137.0)
  assert_eq(p.datum.ellipsoid.b, 6378137.0)
  assert_eq(p.datum.ellipsoid.e2, 0.0)
  assert_eq(p.datum.shift, @types.DatumShift::Identity)
  assert_eq(p.lat_ts, Some(0.0))
}

///|
test "parse UTM north and south defaults" {
  let utm50n = @parser.parse_proj("+proj=utm +zone=50 +datum=WGS84 +units=m")
  assert_eq(utm50n.proj, "utm")
  assert_eq(utm50n.zone, Some(50))
  assert_eq(utm50n.south, false)
  assert_true(approx_eq(utm50n.lon_0, 117.0, 1.0e-12))
  assert_true(approx_eq(utm50n.k_0, 0.9996, 1.0e-12))
  assert_eq(utm50n.x_0, 500000.0)
  assert_eq(utm50n.y_0, 0.0)

  let utm56s = @parser.parse_proj(
    "+proj=utm +zone=56 +south +datum=WGS84 +units=km",
  )
  assert_eq(utm56s.south, true)
  assert_true(approx_eq(utm56s.lon_0, 153.0, 1.0e-12))
  assert_eq(utm56s.y_0, 10000000.0)
  assert_eq(utm56s.to_meter, 1000.0)
}

///|
test "parse CGCS2000 Gauss-Kruger tmerc and Beijing54 towgs84" {
  let cgcs = @parser.parse_proj(
    "+proj=tmerc +lat_0=0 +lon_0=117 +k=1 +x_0=500000 +y_0=0 +ellps=GRS80 +units=m +no_defs",
  )
  assert_eq(cgcs.proj, "tmerc")
  assert_eq(cgcs.lon_0, 117.0)
  assert_eq(cgcs.k_0, 1.0)
  assert_eq(cgcs.datum.ellipsoid.name, "GRS80")

  let bj54 = @parser.parse_proj(
    "+proj=tmerc +lat_0=0 +lon_0=117 +k=1 +x_0=500000 +y_0=0 +ellps=krass +towgs84=15.8,-154.4,-82.3,0.1,-0.2,0.3,1.5 +units=m",
  )
  assert_eq(bj54.datum.ellipsoid.name, "Krassovsky")
  assert_eq(
    bj54.datum.shift,
    @types.DatumShift::SevenParam(15.8, -154.4, -82.3, 0.1, -0.2, 0.3, 1.5),
  )
}

///|
test "parse LCC and AEA standard parallels" {
  let lcc = @parser.parse_proj(
    "+proj=lcc +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +datum=WGS84 +units=us-ft",
  )
  assert_eq(lcc.proj, "lcc")
  assert_eq(lcc.lat_1, Some(25.0))
  assert_eq(lcc.lat_2, Some(47.0))
  assert_eq(lcc.lon_0, 105.0)
  assert_true(approx_eq(lcc.to_meter, 1200.0 / 3937.0, 1.0e-12))
}

///|
test "parser rejects malformed inputs" {
  let missing_proj = try {
    let _ = @parser.parse_proj("+datum=WGS84 +no_defs")
    false
  } catch {
    @types.ProjError::ParseError(_) => true
    _ => false
  }
  assert_true(missing_proj)

  let bad_zone = try {
    let _ = @parser.parse_proj("+proj=utm +zone=61")
    false
  } catch {
    @types.ProjError::InvalidParameter(_) => true
    _ => false
  }
  assert_true(bad_zone)

  let bad_towgs = try {
    let _ = @parser.parse_proj("+proj=longlat +towgs84=1,2,3,4")
    false
  } catch {
    @types.ProjError::InvalidParameter(_) => true
    _ => false
  }
  assert_true(bad_towgs)
}
