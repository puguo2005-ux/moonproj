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
  // Beijing 1954 / 6-degree Gauss-Kruger zones 13..23 (with zone prefix: 21413..21423, no prefix: 21473..21483)
  if code >= 21413 && code <= 21423 {
    let zone = code - 21400
    let lon_0 = zone * 6 - 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=krass +units=m +no_defs"
  }
  if code >= 21473 && code <= 21483 {
    let zone = code - 21460
    let lon_0 = zone * 6 - 3
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=krass +units=m +no_defs"
  }
  // Beijing 1954 / 3-degree Gauss-Kruger zones 25..45 (with zone prefix: 2401..2421, no prefix: 2422..2442)
  if code >= 2401 && code <= 2421 {
    let zone = code - 2401 + 25
    let lon_0 = zone * 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=krass +units=m +no_defs"
  }
  if code >= 2422 && code <= 2442 {
    let idx = code - 2422
    let lon_0 = 75 + idx * 3
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=krass +units=m +no_defs"
  }
  // Xian 1980 / 6-degree & 3-degree Gauss-Kruger (2327..2390)
  if code >= 2327 && code <= 2337 {
    let zone = code - 2327 + 13
    let lon_0 = zone * 6 - 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=IAG75 +units=m +no_defs"
  }
  if code >= 2338 && code <= 2348 {
    let idx = code - 2338
    let lon_0 = 75 + idx * 6
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=IAG75 +units=m +no_defs"
  }
  if code >= 2349 && code <= 2369 {
    let zone = code - 2349 + 25
    let lon_0 = zone * 3
    let x_0 = zone * 1000000 + 500000
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=\{x_0} +y_0=0 +ellps=IAG75 +units=m +no_defs"
  }
  if code >= 2370 && code <= 2390 {
    let idx = code - 2370
    let lon_0 = 75 + idx * 3
    return "+proj=tmerc +lat_0=0 +lon_0=\{lon_0} +k=1 +x_0=500000 +y_0=0 +ellps=IAG75 +units=m +no_defs"
  }
  // NAD83 / UTM zones 1N..23N (26901..26923)
  if code >= 26901 && code <= 26923 {
    let zone = code - 26900
    return "+proj=utm +zone=\{zone} +datum=NAD83 +units=m +no_defs"
  }
  // ETRS89 / UTM zones 28N..38N (25828..25838)
  if code >= 25828 && code <= 25838 {
    let zone = code - 25800
    return "+proj=utm +zone=\{zone} +ellps=GRS80 +units=m +no_defs"
  }
  // GDA94 / MGA zones 48..58 (28348..28358) & GDA2020 / MGA zones 48..58 (7848..7858)
  if code >= 28348 && code <= 28358 {
    let zone = code - 28300
    return "+proj=utm +zone=\{zone} +south +ellps=GRS80 +units=m +no_defs"
  }
  if code >= 7848 && code <= 7858 {
    let zone = code - 7800
    return "+proj=utm +zone=\{zone} +south +ellps=GRS80 +units=m +no_defs"
  }
  // SIRGAS 2000 / UTM zones 17S..25S (31977..31985)
  if code >= 31977 && code <= 31985 {
    let zone = code - 31960
    return "+proj=utm +zone=\{zone} +south +ellps=GRS80 +units=m +no_defs"
  }
  // JGD2000 (2443..2461) & JGD2011 (6669..6687) Japan Plane Rectangular CS Zones I..XIX
  if (code >= 2443 && code <= 2461) || (code >= 6669 && code <= 6687) {
    let idx = if code >= 6669 { code - 6669 } else { code - 2443 }
    let jp_origins = [
      (33.0, 129.5),
      (33.0, 131.0),
      (36.0, 132.16666666666666),
      (33.0, 133.5),
      (36.0, 134.33333333333334),
      (36.0, 136.0),
      (36.0, 137.16666666666666),
      (36.0, 138.5),
      (36.0, 139.83333333333334),
      (40.0, 140.83333333333334),
      (44.0, 140.25),
      (44.0, 142.25),
      (44.0, 144.25),
      (26.0, 142.0),
      (26.0, 127.5),
      (26.0, 124.0),
      (26.0, 131.0),
      (20.0, 136.0),
      (26.0, 154.0),
    ]
    let (lat_0, lon_0) = jp_origins[idx]
    return "+proj=tmerc +lat_0=\{lat_0} +lon_0=\{lon_0} +k=0.9999 +x_0=0 +y_0=0 +ellps=GRS80 +units=m +no_defs"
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
    2154 =>
      "+proj=lcc +lat_0=46.5 +lon_0=3 +lat_1=49 +lat_2=44 +x_0=700000 +y_0=6600000 +ellps=GRS80 +units=m +no_defs"
    2326 =>
      "+proj=tmerc +lat_0=22.31213333333334 +lon_0=114.1785555555556 +k=1 +x_0=836694.05 +y_0=819069.8 +ellps=intl +units=m +no_defs"
    3414 =>
      "+proj=tmerc +lat_0=1.366666666666667 +lon_0=103.8333333333333 +k=1 +x_0=28001.642 +y_0=38744.572 +datum=WGS84 +units=m +no_defs"
    3825 =>
      "+proj=tmerc +lat_0=0 +lon_0=119 +k=0.9999 +x_0=250000 +y_0=0 +ellps=GRS80 +units=m +no_defs"
    3826 =>
      "+proj=tmerc +lat_0=0 +lon_0=121 +k=0.9999 +x_0=250000 +y_0=0 +ellps=GRS80 +units=m +no_defs"
    3978 =>
      "+proj=lcc +lat_0=49 +lon_0=-95 +lat_1=49 +lat_2=77 +x_0=0 +y_0=0 +datum=NAD83 +units=m +no_defs"
    4283 | 4612 | 6668 | 7844 => "+proj=longlat +ellps=GRS80 +no_defs"
    5179 =>
      "+proj=tmerc +lat_0=38 +lon_0=127.5 +k=0.9996 +x_0=1000000 +y_0=2000000 +ellps=GRS80 +units=m +no_defs"
    28992 =>
      "+proj=stere +lat_0=52.15616055555555 +lon_0=5.38763888888889 +k=0.9999079 +x_0=155000 +y_0=463000 +ellps=bessel +units=m +no_defs"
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
