///|
/// Golden cross-format equivalence tests: EPSG == WKT1 == WKT2 == PROJJSON
/// plus PROJ 6+ pipelines and global/national EPSG verification.
fn verify_epsg_all_formats(
  code : Int32,
  lon : Double,
  lat : Double,
) -> Unit raise {
  let crs = @moonproj.CRS::from_epsg(code)
  let wkt1 = crs.to_wkt1()
  let wkt2 = crs.to_wkt2()
  let pjson = crs.to_projjson()

  let p_epsg = @moonproj.transform("EPSG:4326", "EPSG:\{code}", lon, lat)
  let p_wkt1 = @moonproj.transform("EPSG:4326", wkt1, lon, lat)
  let p_wkt2 = @moonproj.transform("EPSG:4326", wkt2, lon, lat)
  let p_json = @moonproj.transform("EPSG:4326", pjson, lon, lat)

  assert_true((p_epsg.x - p_wkt1.x).abs() < 1.0e-5)
  assert_true((p_epsg.y - p_wkt1.y).abs() < 1.0e-5)
  assert_true((p_epsg.x - p_wkt2.x).abs() < 1.0e-5)
  assert_true((p_epsg.y - p_wkt2.y).abs() < 1.0e-5)
  assert_true((p_epsg.x - p_json.x).abs() < 1.0e-5)
  assert_true((p_epsg.y - p_json.y).abs() < 1.0e-5)
}

///|
test "golden format 01: EPSG:4326 WGS84" {
  verify_epsg_all_formats(4326, 116.3974, 39.9093)
}

///|
test "golden format 02: EPSG:3857 WebMercator" {
  verify_epsg_all_formats(3857, 116.3974, 39.9093)
}

///|
test "golden format 03: EPSG:3395 World Mercator" {
  verify_epsg_all_formats(3395, 116.3974, 39.9093)
}

///|
test "golden format 04: EPSG:4087 Equirectangular" {
  verify_epsg_all_formats(4087, 116.3974, 39.9093)
}

///|
test "golden format 05: EPSG:32650 UTM 50N" {
  verify_epsg_all_formats(32650, 116.3974, 39.9093)
}

///|
test "golden format 06: EPSG:32756 UTM 56S" {
  verify_epsg_all_formats(32756, 151.2093, -33.8688)
}

///|
test "golden format 07: EPSG:4527 CGCS2000 GK 3-deg Z39" {
  verify_epsg_all_formats(4527, 116.3974, 39.9093)
}

///|
test "golden format 08: EPSG:4548 CGCS2000 GK CM 117E" {
  verify_epsg_all_formats(4548, 116.3974, 39.9093)
}

///|
test "golden format 09: EPSG:4498 CGCS2000 GK 6-deg Z20" {
  verify_epsg_all_formats(4498, 116.3974, 39.9093)
}

///|
test "golden format 10: EPSG:3035 Europe LAEA" {
  verify_epsg_all_formats(3035, 2.3522, 48.8566)
}

///|
test "golden format 11: EPSG:5070 CONUS Albers" {
  verify_epsg_all_formats(5070, -73.9857, 40.7484)
}

///|
test "golden format 12: EPSG:6933 EASE-Grid 2.0 Global CEA" {
  verify_epsg_all_formats(6933, 116.3974, 39.9093)
}

///|
test "golden format 13: EPSG:8857 Equal Earth" {
  verify_epsg_all_formats(8857, 116.3974, 39.9093)
}

///|
test "golden format 14: EPSG:2154 France RGF93 Lambert-93" {
  verify_epsg_all_formats(2154, 2.3522, 48.8566)
}

///|
test "golden format 15: EPSG:3978 Canada Atlas Lambert" {
  verify_epsg_all_formats(3978, -75.6972, 45.4215)
}

///|
test "golden format 16: EPSG:3414 Singapore SVY21" {
  verify_epsg_all_formats(3414, 103.8198, 1.3521)
}

///|
test "golden format 17: EPSG:3826 Taiwan TWD97 TM2" {
  verify_epsg_all_formats(3826, 121.5654, 25.033)
}

///|
test "golden format 18: EPSG:5179 Korea 2000" {
  verify_epsg_all_formats(5179, 126.978, 37.5665)
}

///|
test "golden format 19: EPSG:6677 Japan JGD2011 Zone IX" {
  verify_epsg_all_formats(6677, 139.6917, 35.6895)
}

///|
test "golden format 20: EPSG:7856 Australia GDA2020 MGA56" {
  verify_epsg_all_formats(7856, 151.2093, -33.8688)
}

///|
test "golden format 21: EPSG:25832 Europe ETRS89 UTM32N" {
  verify_epsg_all_formats(25832, 10.0, 52.0)
}

///|
test "golden format 22: EPSG:26918 US NAD83 UTM18N" {
  verify_epsg_all_formats(26918, -73.9857, 40.7484)
}

///|
test "golden format 23: EPSG:31983 Brazil SIRGAS 2000 UTM23S" {
  verify_epsg_all_formats(31983, -46.6333, -23.5505)
}

///|
test "golden format 24: EPSG:2415 Beijing54 3-deg Z39" {
  verify_epsg_all_formats(2415, 116.3974, 39.9093)
}

///|
test "golden format 25: EPSG:2363 Xian80 3-deg Z39" {
  verify_epsg_all_formats(2363, 116.3974, 39.9093)
}

///|
test "golden format 26: EPSG:28992 Netherlands RD New" {
  verify_epsg_all_formats(28992, 4.9041, 52.3676)
}

///|
test "golden format 27: EPSG:3413 Arctic Polar Stereographic" {
  let crs = @moonproj.CRS::from_epsg(3413)
  let wkt2 = crs.to_wkt2()
  let back = @wkt.parse_wkt2(wkt2)
  assert_eq(back.proj, "stere")
  assert_eq(back.lat_0, 90.0)
  assert_eq(back.lat_ts, Some(70.0))
}

///|
test "golden format 28: EPSG:3031 Antarctic Polar Stereographic" {
  let crs = @moonproj.CRS::from_epsg(3031)
  let pjson = crs.to_projjson()
  let back = @wkt.parse_projjson(pjson)
  assert_eq(back.proj, "stere")
  assert_eq(back.lat_0, -90.0)
  assert_eq(back.lat_ts, Some(-71.0))
}

///|
test "golden pipeline 01: coordinate_frame vs position_vector sign convention" {
  let pv = @pipeline.Pipeline::from_proj(
    "+proj=pipeline +step +proj=helmert +x=10 +y=-20 +z=30 +rx=0.2 +ry=-0.3 +rz=0.4 +s=1.0 +convention=position_vector",
  )
  let cf = @pipeline.Pipeline::from_proj(
    "+proj=pipeline +step +proj=helmert +x=10 +y=-20 +z=30 +rx=-0.2 +ry=0.3 +rz=-0.4 +s=1.0 +convention=coordinate_frame",
  )
  let pt = @types.Coord3D::new(-2178163.0, 4388381.0, 4070297.0)
  let a = pv.forward(pt)
  let b = cf.forward(pt)
  assert_true((a.x - b.x).abs() < 1.0e-10)
  assert_true((a.y - b.y).abs() < 1.0e-10)
  assert_true((a.z - b.z).abs() < 1.0e-10)
}

///|
test "golden pipeline 02: axisswap negative flip (-2, 1)" {
  let pipe = @pipeline.Pipeline::from_proj(
    "+proj=pipeline +step +proj=axisswap +order=-2,1",
  )
  let p = pipe.forward_2d(10.0, 25.0)
  assert_eq(p.x, -25.0)
  assert_eq(p.y, 10.0)
  let b = pipe.inverse_2d(p.x, p.y)
  assert_eq(b.x, 10.0)
  assert_eq(b.y, 25.0)
}

///|
test "golden pipeline 03: deg -> rad -> merc -> km -> inv round-trip" {
  let pipe = @pipeline.Pipeline::from_proj(
    "+proj=pipeline +step +proj=unitconvert +xy_in=deg +xy_out=rad +step +proj=merc +datum=WGS84 +units=m +step +proj=unitconvert +xy_in=m +xy_out=km",
  )
  let p = pipe.forward_2d(116.3974, 39.9093)
  assert_true((p.x - 12957.299298).abs() < 1.0e-4)
  let b = pipe.inverse_2d(p.x, p.y)
  assert_true((b.x - 116.3974).abs() < 1.0e-10)
  assert_true((b.y - 39.9093).abs() < 1.0e-10)
}

///|
test "golden datum 01: 3-param and 7-param ECEF consistency" {
  let wgs = @types.Datum::wgs84()
  let d3 = @types.Datum::beijing54(
    @types.DatumShift::ThreeParam(15.0, -150.0, -80.0),
  )
  let d7 = @types.Datum::beijing54(
    @types.DatumShift::SevenParam(15.0, -150.0, -80.0, 0.0, 0.0, 0.0, 0.0),
  )
  let a = @datum.transform_datum_deg(116.3974, 39.9093, 50.0, d3, wgs)
  let b = @datum.transform_datum_deg(116.3974, 39.9093, 50.0, d7, wgs)
  assert_true((a.x - b.x).abs() < 1.0e-12)
  assert_true((a.y - b.y).abs() < 1.0e-12)
  assert_true((a.z - b.z).abs() < 1.0e-12)
}

///|
test "golden datum 02: South Pole & North Pole ECEF" {
  let wgs = @types.Ellipsoid::wgs84()
  let np = @datum.geodetic_to_ecef_deg(45.0, 90.0, 1000.0, wgs)
  assert_true(np.x.abs() < 1.0e-8)
  assert_true(np.y.abs() < 1.0e-8)
  assert_true((np.z - (wgs.b + 1000.0)).abs() < 1.0e-6)
  let sp = @datum.geodetic_to_ecef_deg(-120.0, -90.0, 2500.0, wgs)
  assert_true((sp.z + wgs.b + 2500.0).abs() < 1.0e-6)
}
