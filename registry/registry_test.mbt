///|
test "lookup core global EPSG definitions" {
  let wgs84 = @registry.lookup_epsg(4326)
  assert_eq(wgs84.proj, "longlat")
  assert_eq(wgs84.datum.name, "WGS84")

  let webmerc = @registry.lookup_epsg_str("EPSG:3857")
  assert_eq(webmerc.proj, "merc")
  assert_eq(webmerc.datum.ellipsoid.a, 6378137.0)
  assert_eq(webmerc.datum.ellipsoid.b, 6378137.0)

  let cgcs = @registry.lookup_epsg_str("epsg:4490")
  assert_eq(cgcs.proj, "longlat")
  assert_eq(cgcs.datum.ellipsoid.name, "GRS80")

  let conus = @registry.lookup_epsg(5070)
  assert_eq(conus.proj, "aea")
  assert_eq(conus.lat_1, Some(29.5))
  assert_eq(conus.lat_2, Some(45.5))
}

///|
test "lookup UTM north and south zones" {
  let bj_utm = @registry.lookup_epsg(32650)
  assert_eq(bj_utm.proj, "utm")
  assert_eq(bj_utm.zone, Some(50))
  assert_eq(bj_utm.south, false)
  assert_eq(bj_utm.lon_0, 117.0)

  let syd_utm = @registry.lookup_epsg(32756)
  assert_eq(syd_utm.proj, "utm")
  assert_eq(syd_utm.zone, Some(56))
  assert_eq(syd_utm.south, true)
  assert_eq(syd_utm.lon_0, 153.0)
  assert_eq(syd_utm.y_0, 10000000.0)
}

///|
test "lookup CGCS2000 3-degree and 6-degree Gauss-Kruger zones" {
  // EPSG:4527 -> CGCS2000 / 3-degree Gauss-Kruger zone 39 (CM 117E, with zone prefix)
  let gk3_pref = @registry.lookup_epsg(4527)
  assert_eq(gk3_pref.proj, "tmerc")
  assert_eq(gk3_pref.lon_0, 117.0)
  assert_eq(gk3_pref.x_0, 39500000.0)
  assert_eq(gk3_pref.k_0, 1.0)

  // EPSG:4548 -> CGCS2000 / 3-degree Gauss-Kruger CM 117E (no zone prefix)
  let gk3_plain = @registry.lookup_epsg(4548)
  assert_eq(gk3_plain.lon_0, 117.0)
  assert_eq(gk3_plain.x_0, 500000.0)

  // EPSG:4498 -> CGCS2000 / 6-degree Gauss-Kruger zone 20 (CM 117E, with zone prefix)
  let gk6_pref = @registry.lookup_epsg(4498)
  assert_eq(gk6_pref.lon_0, 117.0)
  assert_eq(gk6_pref.x_0, 20500000.0)

  // EPSG:4509 -> CGCS2000 / 6-degree Gauss-Kruger CM 117E (no zone prefix)
  let gk6_plain = @registry.lookup_epsg(4509)
  assert_eq(gk6_plain.lon_0, 117.0)
  assert_eq(gk6_plain.x_0, 500000.0)
}

///|
test "helper utm_epsg_for_lonlat and cgcs2000_3deg_epsg" {
  // Beijing (116.3974E, 39.9093N) -> UTM 50N (32650), CGCS2000 3-deg zone 39 (4527 / 4548)
  assert_eq(@registry.utm_epsg_for_lonlat(116.3974, 39.9093), 32650)
  assert_eq(@registry.cgcs2000_3deg_epsg(116.3974, true), 4527)
  assert_eq(@registry.cgcs2000_3deg_epsg(116.3974, false), 4548)

  // Sydney (151.2093E, -33.8688S) -> UTM 56S (32756)
  assert_eq(@registry.utm_epsg_for_lonlat(151.2093, -33.8688), 32756)

  // Unsupported EPSG error check
  let unsupported = try {
    let _ = @registry.lookup_epsg(999999)
    false
  } catch {
    @types.ProjError::UnsupportedEpsg(999999) => true
    _ => false
  }
  assert_true(unsupported)
}
