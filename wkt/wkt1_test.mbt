///|
test "parse real CGCS2000 3-degree Gauss-Kruger .prj WKT1 file" {
  let prj =
    #|PROJCS["CGCS2000 / 3-degree Gauss-Kruger zone 39",
    #|  GEOGCS["China Geodetic Coordinate System 2000",
    #|    DATUM["China_2000",
    #|      SPHEROID["CGCS2000",6378137,298.257222101,AUTHORITY["EPSG","1024"]],
    #|      AUTHORITY["EPSG","1043"]],
    #|    PRIMEM["Greenwich",0,AUTHORITY["EPSG","8901"]],
    #|    UNIT["degree",0.0174532925199433,AUTHORITY["EPSG","9122"]],
    #|    AUTHORITY["EPSG","4490"]],
    #|  PROJECTION["Transverse_Mercator"],
    #|  PARAMETER["latitude_of_origin",0],
    #|  PARAMETER["central_meridian",117],
    #|  PARAMETER["scale_factor",1],
    #|  PARAMETER["false_easting",39500000],
    #|  PARAMETER["false_northing",0],
    #|  UNIT["metre",1,AUTHORITY["EPSG","9001"]],
    #|  AUTHORITY["EPSG","4527"]]
  let p = @wkt.parse_wkt1(prj)
  assert_eq(p.proj, "tmerc")
  assert_eq(p.lon_0, 117.0)
  assert_eq(p.x_0, 39500000.0)
  assert_eq(p.k_0, 1.0)
  assert_eq(p.datum.ellipsoid.a, 6378137.0)
  assert_true((p.datum.ellipsoid.rf - 298.257222101).abs() < 1.0e-9)
}

///|
test "parse ESRI WebMercator Auxiliary Sphere WKT1 and Beijing54 TOWGS84" {
  let esri_3857 =
    #|PROJCS["WGS_1984_Web_Mercator_Auxiliary_Sphere",
    #|  GEOGCS["GCS_WGS_1984",
    #|    DATUM["D_WGS_1984",SPHEROID["WGS_1984",6378137.0,298.257223563]],
    #|    PRIMEM["Greenwich",0.0],UNIT["Degree",0.0174532925199433]],
    #|  PROJECTION["Mercator_Auxiliary_Sphere"],
    #|  PARAMETER["False_Easting",0.0],PARAMETER["False_Northing",0.0],
    #|  PARAMETER["Central_Meridian",0.0],PARAMETER["Standard_Parallel_1",0.0],
    #|  PARAMETER["Auxiliary_Sphere_Type",0.0],UNIT["Meter",1.0]]
  let p = @wkt.parse_wkt1(esri_3857)
  assert_eq(p.proj, "merc")
  assert_eq(p.datum.ellipsoid.e2, 0.0)
  assert_eq(p.raw.get("nadgrids"), Some("@null"))

  let bj54 =
    #|GEOGCS["Beijing 1954",
    #|  DATUM["Beijing_1954",
    #|    SPHEROID["Krassowsky 1940",6378245,298.3],
    #|    TOWGS84[15.8,-154.4,-82.3,0,0,0,0]],
    #|  PRIMEM["Greenwich",0],UNIT["degree",0.0174532925199433]]
  let g = @wkt.parse_wkt1(bj54)
  assert_eq(g.proj, "longlat")
  assert_eq(
    g.datum.shift,
    @types.DatumShift::SevenParam(15.8, -154.4, -82.3, 0.0, 0.0, 0.0, 0.0),
  )
}

///|
test "WKT1 serializer round-trip preserves projection parameters" {
  let orig = @parser.parse_proj(
    "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +ellps=GRS80 +units=m",
  )
  let wkt_str = @wkt.to_wkt1(orig, name="China Albers")
  let reparsed = @wkt.parse_wkt1(wkt_str)
  assert_eq(reparsed.proj, "aea")
  assert_eq(reparsed.lon_0, 105.0)
  assert_eq(reparsed.lat_1, Some(25.0))
  assert_eq(reparsed.lat_2, Some(47.0))
  assert_eq(reparsed.datum.ellipsoid.a, 6378137.0)
}
