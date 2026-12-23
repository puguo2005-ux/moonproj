///|
/// Golden tests for geodesic/rhumb routes, ellipsoidal areas, topocentric ENU/NED/AER,
/// global spatial grids, and GeoJSON reprojection.
fn verify_route_pair(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
) -> Unit raise {
  let wgs = @types.Ellipsoid::wgs84()
  let geo = @geodesic.inverse(lon1, lat1, lon2, lat2, wgs)
  let dest = @geodesic.direct(lon1, lat1, geo.azi1_deg, geo.distance_m, wgs)
  assert_true((dest.lon2_deg - lon2).abs() < 1.0e-7)
  assert_true((dest.lat2_deg - lat2).abs() < 1.0e-7)

  let rhumb = @geodesic.rhumb_inverse(lon1, lat1, lon2, lat2, wgs)
  // True geodesic is always <= rhumb line distance
  assert_true(geo.distance_m <= rhumb.distance_m + 1.0)
  let r_dest = @geodesic.rhumb_direct(
    lon1,
    lat1,
    rhumb.azi1_deg,
    rhumb.distance_m,
    wgs,
  )
  assert_true((r_dest.lon2_deg - lon2).abs() < 1.0e-7)
  assert_true((r_dest.lat2_deg - lat2).abs() < 1.0e-7)
}

///|
test "golden route 01: London -> Tokyo" {
  verify_route_pair(-0.1276, 51.5074, 139.6917, 35.6895)
}

///|
test "golden route 02: Sydney -> Santiago" {
  verify_route_pair(151.2093, -33.8688, -70.6693, -33.4489)
}

///|
test "golden route 03: Paris -> San Francisco" {
  verify_route_pair(2.3522, 48.8566, -122.4194, 37.7749)
}

///|
test "golden route 04: Cairo -> Cape Town (near-meridional)" {
  verify_route_pair(31.2357, 30.0444, 18.4241, -33.9249)
}

///|
test "golden route 05: Singapore -> Los Angeles (trans-Pacific)" {
  verify_route_pair(103.8198, 1.3521, -118.2437, 34.0522)
}

///|
test "golden route 06: Equator east-west rhumb equals geodesic" {
  let wgs = @types.Ellipsoid::wgs84()
  let geo = @geodesic.inverse(0.0, 0.0, 90.0, 0.0, wgs)
  let rhumb = @geodesic.rhumb_inverse(0.0, 0.0, 90.0, 0.0, wgs)
  assert_true((geo.distance_m - rhumb.distance_m).abs() < 1.0)
}

///|
test "golden route 07: Exact meridian arc north-south" {
  let wgs = @types.Ellipsoid::wgs84()
  let geo = @geodesic.inverse(116.0, 0.0, 116.0, 45.0, wgs)
  let rhumb = @geodesic.rhumb_inverse(116.0, 0.0, 116.0, 45.0, wgs)
  assert_true((geo.distance_m - rhumb.distance_m).abs() < 0.01)
}

///|
test "golden route 08: Antipodal fallback never crashes" {
  let wgs = @types.Ellipsoid::wgs84()
  let anti = @geodesic.inverse(0.0, 0.0, 180.0, 0.0, wgs)
  assert_true(anti.distance_m > 19900000.0 && anti.distance_m < 20100000.0)
}

///|
test "golden route 09: Geodesic & Rhumb path interpolation lengths" {
  let wgs = @types.Ellipsoid::wgs84()
  let gp = @geodesic.interpolate_geodesic(
    116.3974, 39.9093, -0.1276, 51.5074, 20, wgs,
  )
  let rp = @geodesic.interpolate_rhumb(
    116.3974, 39.9093, -0.1276, 51.5074, 20, wgs,
  )
  assert_eq(gp.length(), 21)
  assert_eq(rp.length(), 21)
  // Great-circle Beijing -> London arcs further north than constant-bearing rhumb
  assert_true(gp[10].y > rp[10].y + 5.0)
}

///|
test "golden area 01: Northern Hemisphere area = half of Earth" {
  let wgs = @types.Ellipsoid::wgs84()
  // Combine 4 octants covering the Northern Hemisphere
  let o1 = [
    @types.Coord2D::new(0.0, 0.0),
    @types.Coord2D::new(90.0, 0.0),
    @types.Coord2D::new(0.0, 90.0),
  ]
  let a = @geodesic.polygon_area_m2(o1, wgs) * 4.0 / 1.0e6
  assert_true((a - 255032810.862).abs() < 0.01)
}

///|
test "golden area 02: Geodesic circle area matches pi*r^2 at small radius" {
  let wgs = @types.Ellipsoid::wgs84()
  let r = 10000.0 // 10 km circle
  let ring = @geodesic.geodesic_circle(116.3974, 39.9093, r, 180, wgs)
  let area = @geodesic.polygon_area_m2(ring, wgs)
  let flat_area = @types.PI * r * r
  // Relative error < 0.1% for 10 km radius
  assert_true((area - flat_area).abs() / flat_area < 0.001)
}

///|
test "golden topocentric 01: ENU cardinal axes at equator" {
  let obs = @topocentric.Observer::wgs84(0.0, 0.0, 0.0)
  let east_pt = obs.enu_to_geodetic(@topocentric.Enu::{
    east: 1000.0,
    north: 0.0,
    up: 0.0,
  })
  assert_true(east_pt.x > 0.0 && east_pt.y.abs() < 1.0e-10)
  let north_pt = obs.enu_to_geodetic(@topocentric.Enu::{
    east: 0.0,
    north: 1000.0,
    up: 0.0,
  })
  assert_true(north_pt.y > 0.0 && north_pt.x.abs() < 1.0e-10)
}

///|
test "golden topocentric 02: AER zenith point (elevation = 90 deg)" {
  let obs = @topocentric.Observer::wgs84(116.3974, 39.9093, 50.0)
  let aer = obs.geodetic_to_aer(116.3974, 39.9093, 1050.0)
  assert_true((aer.elevation_deg - 90.0).abs() < 1.0e-6)
  assert_true((aer.range_m - 1000.0).abs() < 1.0e-5)
}

///|
test "golden topocentric 03: AER cardinal azimuths N=0, E=90, S=180, W=270" {
  assert_true(
    (@topocentric.enu_to_aer(@topocentric.Enu::{
      east: 0.0,
      north: 100.0,
      up: 0.0,
    }).azimuth_deg -
    0.0).abs() <
    1.0e-9,
  )
  assert_true(
    (@topocentric.enu_to_aer(@topocentric.Enu::{
      east: 100.0,
      north: 0.0,
      up: 0.0,
    }).azimuth_deg -
    90.0).abs() <
    1.0e-9,
  )
  assert_true(
    (@topocentric.enu_to_aer(@topocentric.Enu::{
      east: 0.0,
      north: -100.0,
      up: 0.0,
    }).azimuth_deg -
    180.0).abs() <
    1.0e-9,
  )
  assert_true(
    (@topocentric.enu_to_aer(@topocentric.Enu::{
      east: -100.0,
      north: 0.0,
      up: 0.0,
    }).azimuth_deg -
    270.0).abs() <
    1.0e-9,
  )
}

///|
test "golden topocentric 04: Southern Hemisphere observer round-trip" {
  let obs = @topocentric.Observer::wgs84(151.2093, -33.8688, 20.0)
  let ned = @topocentric.Ned::{ north: -500.0, east: 800.0, down: -150.0, }
  let g = obs.ned_to_geodetic(ned)
  let back = obs.geodetic_to_ned(g.x, g.y, g.z)
  assert_true((back.north - -500.0).abs() < 1.0e-6)
  assert_true((back.east - 800.0).abs() < 1.0e-6)
  assert_true((back.down - -150.0).abs() < 1.0e-6)
}

///|
test "golden grid 01: MGRS Norway special Zone 32V" {
  // Bergen, Norway (5.3221E, 60.3913N) is in special UTM zone 32V instead of 31V
  let code = @grid.mgrs_encode(5.3221, 60.3913, precision=4)
  assert_true(code.has_prefix("32V"))
  let back = @grid.mgrs_decode(code)
  assert_true((back.x - 5.3221).abs() < 1.0e-3)
  assert_true((back.y - 60.3913).abs() < 1.0e-3)
}

///|
test "golden grid 02: MGRS precision levels 1..5 consistency" {
  let p5 = @grid.mgrs_encode(116.3974, 39.9093, precision=5)
  let p3 = @grid.mgrs_encode(116.3974, 39.9093, precision=3)
  let p1 = @grid.mgrs_encode(116.3974, 39.9093, precision=1)
  assert_eq(p5.length(), 15)
  assert_eq(p3.length(), 11)
  assert_eq(p1.length(), 7)
  assert_true(p5.has_prefix("50SMK"))
  assert_true(p3.has_prefix("50SMK"))
  assert_true(p1.has_prefix("50SMK"))
}

///|
test "golden grid 03: Plus Code precision 8, 10, 11, 12" {
  let c8 = @grid.olc_encode(-73.9857, 40.7484, code_len=8)
  let c10 = @grid.olc_encode(-73.9857, 40.7484, code_len=10)
  let c12 = @grid.olc_encode(-73.9857, 40.7484, code_len=12)
  assert_true(c8.has_suffix("+"))
  assert_true(c10.length() == 11)
  assert_true(c12.length() == 13)
  let b12 = @grid.olc_decode(c12)
  assert_true((b12.center_lon - -73.9857).abs() < 2.0e-5)
  assert_true((b12.center_lat - 40.7484).abs() < 2.0e-5)
}

///|
test "golden grid 04: Geohash neighbors symmetry" {
  let center = @grid.geohash_encode(2.3522, 48.8566, precision=6)
  let nb = @grid.geohash_neighbors(center)
  // North neighbor's South neighbor must equal center
  let north = nb[0]
  let north_nb = @grid.geohash_neighbors(north)
  assert_eq(north_nb[4], center)
  // East neighbor's West neighbor must equal center
  let east = nb[2]
  let east_nb = @grid.geohash_neighbors(east)
  assert_eq(east_nb[6], center)
}

///|
test "golden grid 05: Maidenhead precision 2, 4, 6, 8" {
  let m2 = @grid.maidenhead_encode(-0.1276, 51.5074, precision=2)
  let m4 = @grid.maidenhead_encode(-0.1276, 51.5074, precision=4)
  let m6 = @grid.maidenhead_encode(-0.1276, 51.5074, precision=6)
  let m8 = @grid.maidenhead_encode(-0.1276, 51.5074, precision=8)
  assert_eq(m2, "IO")
  assert_eq(m4, "IO91")
  assert_true(m6.has_prefix("IO91"))
  assert_true(m8.has_prefix(m6))
  let b8 = @grid.maidenhead_decode(m8)
  assert_true(-0.1276 >= b8.min_lon && -0.1276 <= b8.max_lon)
  assert_true(51.5074 >= b8.min_lat && 51.5074 <= b8.max_lat)
}

///|
test "golden grid 06: Web Tiles zoom 0..18 and Quadkey bijection" {
  let zooms = [0, 1, 5, 10, 14, 18]
  for i = 0; i < zooms.length(); i = i + 1 {
    let z = zooms[i]
    let t = @grid.lonlat_to_tile(139.6917, 35.6895, z)
    let qk = @grid.tile_to_quadkey(t)
    assert_eq(qk.length(), z)
    assert_eq(@grid.quadkey_to_tile(qk), t)
  }
}

///|
test "golden geojson 01: GeoJSON reproject WGS84 -> Equal Earth -> WGS84" {
  let ls =
    #|{"type":"LineString","coordinates":[[-120.0,35.0],[0.0,50.0],[120.0,35.0]]}
  let p = @geojson.reproject_geojson_str(ls, "EPSG:4326", "EPSG:8857")
  let back = @geojson.reproject_geojson_str(p, "EPSG:8857", "EPSG:4326")
  assert_true(back.contains("LineString"))
}

///|
test "golden geojson 02: GeoJSON reproject using WKT2 target CRS" {
  let pt =
    #|{"type":"Point","coordinates":[116.3974,39.9093]}
  let wkt2 = @moonproj.CRS::from_epsg(4527).to_wkt2()
  let out = @geojson.reproject_geojson_str(pt, "EPSG:4326", wkt2)
  assert_true(out.contains("39448473"))
}

///|
test "golden geojson 03: GeoJSON reproject rejects invalid JSON cleanly" {
  let bad = try {
    let _ = @geojson.reproject_geojson_str(
      "{not json", "EPSG:4326", "EPSG:3857",
    )
    false
  } catch {
    @types.ProjError::ParseError(_) => true
    _ => false
  }
  assert_true(bad)
}
