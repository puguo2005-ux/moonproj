///|
test "registry catalog lists 440+ codes and supports keyword search" {
  let all = @registry.list_supported_epsg()
  assert_true(all.length() >= 440)

  let cn = @registry.search_epsg("117E", limit=10)
  assert_true(cn.length() >= 2)
  assert_eq(cn[0].code, 4527)

  let hk = @registry.search_epsg("Hong Kong", limit=5)
  assert_true(hk.length() >= 1)
  assert_eq(hk[0].code, 2326)

  let rec_bj = @registry.recommend_epsg_for_lonlat(116.3974, 39.9093)
  assert_true(rec_bj.length() >= 4)
  assert_eq(rec_bj[0].code, 4527)
}
