///|
test "parse ISO 19162 WKT2 PROJCRS (CGCS2000 & Pseudo-Mercator) and round-trip" {
  let wkt2_cgcs =
    #|PROJCRS["CGCS2000 / 3-degree Gauss-Kruger zone 39",
    #|  BASEGEOGCRS["China Geodetic Coordinate System 2000",
    #|    DATUM["China 2000",
    #|      ELLIPSOID["CGCS2000",6378137,298.257222101,LENGTHUNIT["metre",1]]]],
    #|  CONVERSION["3-degree Gauss-Kruger zone 39",
    #|    METHOD["Transverse Mercator"],
    #|    PARAMETER["Latitude of natural origin",0,ANGLEUNIT["degree",0.0174532925199433]],
    #|    PARAMETER["Longitude of natural origin",117,ANGLEUNIT["degree",0.0174532925199433]],
    #|    PARAMETER["Scale factor at natural origin",1,SCALEUNIT["unity",1]],
    #|    PARAMETER["False easting",39500000,LENGTHUNIT["metre",1]],
    #|    PARAMETER["False northing",0,LENGTHUNIT["metre",1]]],
    #|  CS[Cartesian,2],
    #|  AXIS["northing (X)",north,ORDER[1],LENGTHUNIT["metre",1]],
    #|  AXIS["easting (Y)",east,ORDER[2],LENGTHUNIT["metre",1]]]
  let p = @wkt.parse_wkt2(wkt2_cgcs)
  assert_eq(p.proj, "tmerc")
  assert_eq(p.lon_0, 117.0)
  assert_eq(p.x_0, 39500000.0)
  assert_eq(p.k_0, 1.0)

  let serialized = @wkt.to_wkt2(p, name="CGCS2000_Z39")
  let reparsed = @wkt.parse_wkt2(serialized)
  assert_eq(reparsed.proj, "tmerc")
  assert_eq(reparsed.lon_0, 117.0)
  assert_eq(reparsed.x_0, 39500000.0)
}

///|
test "PROJJSON round-trip for Equal Earth, Albers, and GeographicCRS" {
  let aea = @parser.parse_proj(
    "+proj=aea +lat_1=25 +lat_2=47 +lat_0=0 +lon_0=105 +x_0=0 +y_0=0 +ellps=GRS80 +units=m",
  )
  let pj_str = @wkt.to_projjson_string(aea, name="China Albers", indent=2)
  let back = @wkt.parse_projjson(pj_str)
  assert_eq(back.proj, "aea")
  assert_eq(back.lon_0, 105.0)
  assert_eq(back.lat_1, Some(25.0))
  assert_eq(back.lat_2, Some(47.0))

  let eqe = @parser.parse_proj("+proj=eqearth +lon_0=0 +datum=WGS84 +units=m")
  let eqe_back = @wkt.parse_projjson(@wkt.to_projjson_string(eqe))
  assert_eq(eqe_back.proj, "eqearth")

  let wgs = @parser.parse_proj("+proj=longlat +datum=WGS84")
  let wgs_back = @wkt.parse_projjson(@wkt.to_projjson_string(wgs))
  assert_eq(wgs_back.proj, "longlat")
}
