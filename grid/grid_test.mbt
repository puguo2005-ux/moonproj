///|
test "MGRS encode and decode for Beijing Tiananmen and Southern Hemisphere Sydney" {
  // Beijing Tiananmen (116.3974E, 39.9093N) -> exact NGA MGRS 50SMK4849417864
  let bj = @grid.mgrs_encode(116.3974, 39.9093, precision=5)
  assert_eq(bj, "50SMK4849417864")
  let bj_back = @grid.mgrs_decode(bj)
  assert_true((bj_back.x - 116.3974).abs() < 1.0e-4)
  assert_true((bj_back.y - 39.9093).abs() < 1.0e-4)

  // Sydney (-33.8688S, 151.2093E) -> Southern Hemisphere Band H
  let syd = @grid.mgrs_encode(151.2093, -33.8688, precision=4)
  assert_true(syd.has_prefix("56H"))
  let syd_back = @grid.mgrs_decode(syd)
  assert_true((syd_back.x - 151.2093).abs() < 1.0e-3)
  assert_true((syd_back.y - -33.8688).abs() < 1.0e-3)
}

///|
test "Google Plus Codes (OLC) 10-char and 11-char encode/decode" {
  let code10 = @grid.olc_encode(116.3974, 39.9093, code_len=10)
  assert_eq(code10.length(), 11) // 8 + '+' + 2
  let b10 = @grid.olc_decode(code10)
  assert_true((b10.center_lon - 116.3974).abs() < 0.0002)
  assert_true((b10.center_lat - 39.9093).abs() < 0.0002)

  let code11 = @grid.olc_encode(116.3974, 39.9093, code_len=11)
  assert_eq(code11.length(), 12)
  let b11 = @grid.olc_decode(code11)
  assert_true((b11.center_lon - 116.3974).abs() < 0.00005)
  assert_true((b11.center_lat - 39.9093).abs() < 0.00005)
}

///|
test "Geohash encode, decode, and 8-neighbor ring" {
  // Beijing Tiananmen geohash starts with "wx4g0"
  let gh = @grid.geohash_encode(116.3974, 39.9093, precision=7)
  assert_true(gh.has_prefix("wx4g0"))
  let b = @grid.geohash_decode(gh)
  assert_true(116.3974 >= b.min_lon && 116.3974 <= b.max_lon)
  assert_true(39.9093 >= b.min_lat && 39.9093 <= b.max_lat)

  let neighbors = @grid.geohash_neighbors(gh)
  assert_eq(neighbors.length(), 8)
  for i = 0; i < 8; i = i + 1 {
    assert_true(neighbors[i] != gh)
  }
}

///|
test "Maidenhead locator and Web Map Tile XYZ <-> Quadkey" {
  let mh = @grid.maidenhead_encode(116.3974, 39.9093, precision=6)
  assert_eq(mh, "OM89ev")
  let mh_b = @grid.maidenhead_decode(mh)
  assert_true(116.3974 >= mh_b.min_lon && 116.3974 <= mh_b.max_lon)
  assert_true(39.9093 >= mh_b.min_lat && 39.9093 <= mh_b.max_lat)

  let tile = @grid.lonlat_to_tile(116.3974, 39.9093, 12)
  let tb = @grid.tile_to_bbox(tile)
  assert_true(116.3974 >= tb.min_lon && 116.3974 <= tb.max_lon)
  assert_true(39.9093 >= tb.min_lat && 39.9093 <= tb.max_lat)

  let qk = @grid.tile_to_quadkey(tile)
  assert_eq(qk.length(), 12)
  assert_eq(@grid.quadkey_to_tile(qk), tile)
}
