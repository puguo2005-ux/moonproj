///|
/// End-to-end verification across all 34 Chinese provincial capitals & SARs:
/// automatic CGCS2000 3-degree Gauss-Kruger zone, UTM zone, GCJ-02/BD-09, MGRS, Plus Code, Geohash, Maidenhead.
fn verify_china_city(lon : Double, lat : Double) -> Unit raise {
  // 1. Auto CGCS2000 3-degree Gauss-Kruger (both prefixed and unprefixed)
  let gk_pref = @registry.cgcs2000_3deg_epsg(lon, true)
  let gk_plain = @registry.cgcs2000_3deg_epsg(lon, false)
  let tf_gk1 = @moonproj.Transformer::from_epsg(4490, gk_pref)
  let xy1 = tf_gk1.forward(lon, lat)
  let back1 = tf_gk1.inverse(xy1.x, xy1.y)
  assert_true((back1.x - lon).abs() < 1.0e-9)
  assert_true((back1.y - lat).abs() < 1.0e-9)

  let tf_gk2 = @moonproj.Transformer::from_epsg(4490, gk_plain)
  let xy2 = tf_gk2.forward(lon, lat)
  assert_true((xy1.y - xy2.y).abs() < 1.0e-6)

  // 2. Auto WGS84 UTM round-trip
  let utm_epsg = @registry.utm_epsg_for_lonlat(lon, lat)
  let tf_utm = @moonproj.Transformer::from_epsg(4326, utm_epsg)
  let utm_xy = tf_utm.forward(lon, lat)
  let utm_back = tf_utm.inverse(utm_xy.x, utm_xy.y)
  assert_true((utm_back.x - lon).abs() < 1.0e-9)
  assert_true((utm_back.y - lat).abs() < 1.0e-9)

  // 3. GCJ-02 & BD-09 iterative round-trip
  let gcj = @china.wgs84_to_gcj02(lon, lat)
  let gcj_back = @china.gcj02_to_wgs84(gcj.x, gcj.y)
  assert_true((gcj_back.x - lon).abs() < 1.0e-10)
  assert_true((gcj_back.y - lat).abs() < 1.0e-10)
  let bd = @china.wgs84_to_bd09(lon, lat)
  let bd_back = @china.bd09_to_wgs84(bd.x, bd.y)
  assert_true((bd_back.x - lon).abs() < 1.0e-10)
  assert_true((bd_back.y - lat).abs() < 1.0e-10)

  // 4. Spatial grids: MGRS, Plus Code, Geohash, Maidenhead
  let mgrs = @grid.mgrs_encode(lon, lat, precision=5)
  let m_back = @grid.mgrs_decode(mgrs)
  assert_true((m_back.x - lon).abs() < 1.0e-4)
  assert_true((m_back.y - lat).abs() < 1.0e-4)

  let olc = @grid.olc_encode(lon, lat, code_len=10)
  let ob = @grid.olc_decode(olc)
  assert_true((ob.center_lon - lon).abs() < 2.0e-4)
  assert_true((ob.center_lat - lat).abs() < 2.0e-4)

  let gh = @grid.geohash_encode(lon, lat, precision=7)
  let gb = @grid.geohash_decode(gh)
  assert_true(lon >= gb.min_lon && lon <= gb.max_lon)
  assert_true(lat >= gb.min_lat && lat <= gb.max_lat)

  let mh = @grid.maidenhead_encode(lon, lat, precision=6)
  let mb = @grid.maidenhead_decode(mh)
  assert_true(lon >= mb.min_lon && lon <= mb.max_lon)
  assert_true(lat >= mb.min_lat && lat <= mb.max_lat)
}

///|
test "china city 01: Beijing" {
  verify_china_city(116.3974, 39.9093)
}

///|
test "china city 02: Shanghai" {
  verify_china_city(121.4737, 31.2304)
}

///|
test "china city 03: Tianjin" {
  verify_china_city(117.2009, 39.0842)
}

///|
test "china city 04: Chongqing" {
  verify_china_city(106.5516, 29.563)
}

///|
test "china city 05: Harbin" {
  verify_china_city(126.535, 45.8038)
}

///|
test "china city 06: Changchun" {
  verify_china_city(125.3235, 43.8171)
}

///|
test "china city 07: Shenyang" {
  verify_china_city(123.4315, 41.8057)
}

///|
test "china city 08: Hohhot" {
  verify_china_city(111.7492, 40.8426)
}

///|
test "china city 09: Shijiazhuang" {
  verify_china_city(114.5149, 38.0428)
}

///|
test "china city 10: Taiyuan" {
  verify_china_city(112.5489, 37.8706)
}

///|
test "china city 11: Jinan" {
  verify_china_city(117.1201, 36.6512)
}

///|
test "china city 12: Zhengzhou" {
  verify_china_city(113.6254, 34.7466)
}

///|
test "china city 13: Xi'an" {
  verify_china_city(108.9398, 34.3416)
}

///|
test "china city 14: Lanzhou" {
  verify_china_city(103.8343, 36.0611)
}

///|
test "china city 15: Xining" {
  verify_china_city(101.7782, 36.6171)
}

///|
test "china city 16: Yinchuan" {
  verify_china_city(106.2309, 38.4872)
}

///|
test "china city 17: Urumqi" {
  verify_china_city(87.6168, 43.8256)
}

///|
test "china city 18: Nanjing" {
  verify_china_city(118.7969, 32.0603)
}

///|
test "china city 19: Hangzhou" {
  verify_china_city(120.1551, 30.2741)
}

///|
test "china city 20: Hefei" {
  verify_china_city(117.2272, 31.8206)
}

///|
test "china city 21: Fuzhou" {
  verify_china_city(119.2965, 26.0745)
}

///|
test "china city 22: Nanchang" {
  verify_china_city(115.8582, 28.6829)
}

///|
test "china city 23: Wuhan" {
  verify_china_city(114.3054, 30.5931)
}

///|
test "china city 24: Changsha" {
  verify_china_city(112.9388, 28.2282)
}

///|
test "china city 25: Guangzhou" {
  verify_china_city(113.2644, 23.1291)
}

///|
test "china city 26: Nanning" {
  verify_china_city(108.3665, 22.817)
}

///|
test "china city 27: Haikou" {
  verify_china_city(110.1983, 20.044)
}

///|
test "china city 28: Chengdu" {
  verify_china_city(104.0668, 30.5728)
}

///|
test "china city 29: Guiyang" {
  verify_china_city(106.6302, 26.6477)
}

///|
test "china city 30: Kunming" {
  verify_china_city(102.8329, 24.8801)
}

///|
test "china city 31: Lhasa" {
  verify_china_city(91.1721, 29.6525)
}

///|
test "china city 32: Hong Kong" {
  verify_china_city(114.1694, 22.3193)
}

///|
test "china city 33: Macau" {
  verify_china_city(113.5439, 22.1987)
}

///|
test "china city 34: Taipei" {
  verify_china_city(121.5654, 25.033)
}
