///|
/// Return the canonical PROJ string for a supported EPSG code.
/// Covers core global CRSs (4326, 3857, 3395, 4087, 4269, 4258, 27700, 3035, 5070),
/// all 120 WGS84 UTM zones (32601-32660, 32701-32760),
/// and China CGCS2000 / Beijing54 / Xian80 definitions (4490, 4491-4554, 4214, 4610).
pub fn lookup_epsg_proj_string(code : Int32) -> String raise @types.ProjError {
  if code >= 32601 && code <= 32660 {
    let zone = code - 32600
    return "+proj=utm +zone=\{zone} +datum=WGS84 +units=m +no_defs"
  }
  if code >= 32701 && code <= 32760 {
    let zone = code - 32700
    return "+proj=utm +zone=\{zone} +south +datum=WGS84 +units=m +no_defs"
  }
  // CGCS2000 / 6-degree Gauss-Kruger zones 13..23 (with zone prefix in x_0)
  if code >= 4491 && code <= 4501 {
    let zone = code - 4491 + 13
    let lon_0 = zone * 6 - 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=GRS80 +units=m +no_defs"
  }
  // CGCS2000 / 6-degree Gauss-Kruger CM 75E..135E (without zone prefix)
  if code >= 4502 && code <= 4512 {
    let idx = code - 4502
    let lon_0 = 75 + idx * 6
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=GRS80 +units=m +no_defs"
  }
  // CGCS2000 / 3-degree Gauss-Kruger zones 25..45 (with zone prefix in x_0)
  if code >= 4513 && code <= 4533 {
    let zone = code - 4513 + 25
    let lon_0 = zone * 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=GRS80 +units=m +no_defs"
  }
  // CGCS2000 / 3-degree Gauss-Kruger CM 75E..135E (without zone prefix)
  if code >= 4534 && code <= 4554 {
    let idx = code - 4534
    let lon_0 = 75 + idx * 3
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=GRS80 +units=m +no_defs"
  }
  match code {
    4326 => "+proj=longlat +datum=WGS84 +no_defs"
    3857 | 900913 =>
      "+proj=merc +a=6378137 +b=6378137 +lat_ts=0 +lon_0=0 +x_0=0 +y_0=0 +k=1 +units=m +nadgrids=@null +wktext +no_defs"
    4490 => "+proj=longlat +ellps=GRS80 +no_defs"
    4214 => "+proj=longlat +ellps=krass +no_defs"
    4610 => "+proj=longlat +ellps=IAG75 +no_defs"
    4269 => "+proj=longlat +datum=NAD83 +no_defs"
    4258 => "+proj=longlat +ellps=GRS80 +no_defs"
    3395 =>
      "+proj=merc +lon_0=0 +k=1 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    4087 =>
      "+proj=eqc +lat_ts=0 +lat_0=0 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    27700 =>
      "+proj=tmerc +lat_0=49 +lon_0=-2 +k=0.9996012717 +x_0=400000 +y_0=-100000 +datum=OSGB36 +units=m +no_defs"
    3035 =>
      "+proj=laea +lat_0=52 +lon_0=10 +x_0=4321000 +y_0=3210000 +ellps=GRS80 +units=m +no_defs"
    3031 =>
      "+proj=stere +lat_0=-90 +lat_ts=-71 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    3413 =>
      "+proj=stere +lat_0=90 +lat_ts=70 +lon_0=-45 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    3995 =>
      "+proj=stere +lat_0=90 +lat_ts=71 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    32661 =>
      "+proj=stere +lat_0=90 +lon_0=0 +k=0.994 +x_0=2000000 +y_0=2000000 +datum=WGS84 +units=m +no_defs"
    32761 =>
      "+proj=stere +lat_0=-90 +lon_0=0 +k=0.994 +x_0=2000000 +y_0=2000000 +datum=WGS84 +units=m +no_defs"
    3574 =>
      "+proj=laea +lat_0=90 +lon_0=-40 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    3409 =>
      "+proj=laea +lat_0=-90 +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    5070 =>
      "+proj=aea +lat_0=23 +lon_0=-96 +lat_1=29.5 +lat_2=45.5 +x_0=0 +y_0=0 +datum=NAD83 +units=m +no_defs"
    6933 =>
      "+proj=cea +lon_0=0 +lat_ts=30 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    8857 =>
      "+proj=eqearth +lon_0=0 +x_0=0 +y_0=0 +datum=WGS84 +units=m +no_defs"
    _ => raise @types.ProjError::UnsupportedEpsg(code)
  }
}

///|
/// Look up an EPSG code and return parsed `ProjParams`.
pub fn lookup_epsg(code : Int32) -> @parser.ProjParams raise @types.ProjError {
  let proj_str = lookup_epsg_proj_string(code)
  @parser.parse_proj(proj_str)
}

///|
fn strip_epsg_prefix(raw : String) -> String {
  let trimmed = raw.trim().to_owned()
  let buf = StringBuilder()
  let chars : Array[Char] = []
  for c in trimmed {
    chars.push(c)
  }
  if chars.length() >= 5 {
    let c0 = chars[0]
    let c1 = chars[1]
    let c2 = chars[2]
    let c3 = chars[3]
    let c4 = chars[4]
    let is_epsg = (c0 == 'E' || c0 == 'e') &&
      (c1 == 'P' || c1 == 'p') &&
      (c2 == 'S' || c2 == 's') &&
      (c3 == 'G' || c3 == 'g') &&
      c4 == ':'
    if is_epsg {
      for i = 5; i < chars.length(); i = i + 1 {
        buf.write_char(chars[i])
      }
      return buf.to_string().trim().to_owned()
    }
  }
  trimmed
}

///|
/// Parse an EPSG string such as `"EPSG:4326"`, `"epsg:3857"`, or `"4548"` into an integer code.
pub fn parse_epsg_code(raw : String) -> Int32 raise @types.ProjError {
  let num_str = strip_epsg_prefix(raw)
  @string.parse_int(num_str) catch {
    _ => raise @types.ProjError::ParseError("invalid EPSG identifier: \{raw}")
  }
}

///|
/// Look up a CRS by EPSG identifier string (e.g. `"EPSG:4548"` or `"3857"`).
pub fn lookup_epsg_str(
  raw : String,
) -> @parser.ProjParams raise @types.ProjError {
  let code = parse_epsg_code(raw)
  lookup_epsg(code)
}

///|
/// Compute the recommended WGS84 UTM EPSG code (32601..32660 or 32701..32760) for `(lon_deg, lat_deg)`.
pub fn utm_epsg_for_lonlat(
  lon_deg : Double,
  lat_deg : Double,
) -> Int32 raise @types.ProjError {
  if lon_deg < -180.0 || lon_deg > 180.0 || lat_deg < -80.0 || lat_deg > 84.0 {
    raise @types.ProjError::OutOfDomain(
      "UTM requires lon in [-180, 180] and lat in [-80, 84]",
    )
  }
  let mut zone = ((lon_deg + 180.0) / 6.0).floor().to_int() + 1
  if zone < 1 {
    zone = 1
  } else if zone > 60 {
    zone = 60
  }
  if lat_deg >= 0.0 {
    32600 + zone
  } else {
    32700 + zone
  }
}

///|
/// Compute the recommended CGCS2000 3-degree Gauss-Kruger EPSG code for China longitudes (73.5°E .. 136.5°E).
pub fn cgcs2000_3deg_epsg(
  lon_deg : Double,
  with_zone_prefix : Bool,
) -> Int32 raise @types.ProjError {
  if lon_deg < 73.5 || lon_deg > 136.5 {
    raise @types.ProjError::OutOfDomain(
      "CGCS2000 3-degree Gauss-Kruger covers longitudes [73.5, 136.5]",
    )
  }
  let mut zone = ((lon_deg + 1.5) / 3.0).floor().to_int()
  if zone < 25 {
    zone = 25
  } else if zone > 45 {
    zone = 45
  }
  if with_zone_prefix {
    4513 + (zone - 25)
  } else {
    4534 + (zone - 25)
  }
}
