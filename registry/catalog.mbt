///|
/// Structured metadata describing a built-in EPSG Coordinate Reference System.
#derive(Debug, Eq)
pub(all) struct EpsgInfo {
  code : Int32
  name : String
  region : String
  proj_str : String
}

///|
/// Describe a supported EPSG code with human-readable title, applicable region, and PROJ string.
pub fn describe_epsg(code : Int32) -> EpsgInfo raise @types.ProjError {
  let proj_str = lookup_epsg_proj_string(code)
  if code >= 32601 && code <= 32660 {
    let z = code - 32600
    let w = (z - 1) * 6 - 180
    let e = w + 6
    return {
      code,
      name: "WGS 84 / UTM zone \{z}N",
      region: "Global Northern (\{w}°..\{e}°)",
      proj_str,
    }
  }
  if code >= 32701 && code <= 32760 {
    let z = code - 32700
    let w = (z - 1) * 6 - 180
    let e = w + 6
    return {
      code,
      name: "WGS 84 / UTM zone \{z}S",
      region: "Global Southern (\{w}°..\{e}°)",
      proj_str,
    }
  }
  if code >= 4491 && code <= 4501 {
    let z = code - 4491 + 13
    let cm = z * 6 - 3
    return {
      code,
      name: "CGCS2000 / 6-degree Gauss-Kruger zone \{z} (CM \{cm}E)",
      region: "China 6° Zone \{z} (CM \{cm}°E, 带号前缀)",
      proj_str,
    }
  }
  if code >= 4502 && code <= 4512 {
    let cm = 75 + (code - 4502) * 6
    return {
      code,
      name: "CGCS2000 / 6-degree Gauss-Kruger CM \{cm}E",
      region: "China 6° (CM \{cm}°E,无带号)",
      proj_str,
    }
  }
  if code >= 4513 && code <= 4533 {
    let z = code - 4513 + 25
    let cm = z * 3
    return {
      code,
      name: "CGCS2000 / 3-degree Gauss-Kruger zone \{z} (CM \{cm}E)",
      region: "China 3° Zone \{z} (CM \{cm}°E, 带号前缀)",
      proj_str,
    }
  }
  if code >= 4534 && code <= 4554 {
    let cm = 75 + (code - 4534) * 3
    return {
      code,
      name: "CGCS2000 / 3-degree Gauss-Kruger CM \{cm}E",
      region: "China 3° (CM \{cm}°E,无带号)",
      proj_str,
    }
  }
  if code >= 21413 && code <= 21423 {
    let z = code - 21400
    return {
      code,
      name: "Beijing 1954 / 6-degree Gauss-Kruger zone \{z}",
      region: "China Beijing54 6° Zone \{z}",
      proj_str,
    }
  }
  if code >= 21473 && code <= 21483 {
    let z = code - 21460
    let cm = z * 6 - 3
    return {
      code,
      name: "Beijing 1954 / 6-degree Gauss-Kruger CM \{cm}E",
      region: "China Beijing54 6° CM \{cm}°E",
      proj_str,
    }
  }
  if code >= 2401 && code <= 2421 {
    let z = code - 2401 + 25
    return {
      code,
      name: "Beijing 1954 / 3-degree Gauss-Kruger zone \{z}",
      region: "China Beijing54 3° Zone \{z}",
      proj_str,
    }
  }
  if code >= 2422 && code <= 2442 {
    let cm = 75 + (code - 2422) * 3
    return {
      code,
      name: "Beijing 1954 / 3-degree Gauss-Kruger CM \{cm}E",
      region: "China Beijing54 3° CM \{cm}°E",
      proj_str,
    }
  }
  if code >= 2327 && code <= 2390 {
    return {
      code,
      name: "Xian 1980 / Gauss-Kruger (\{code})",
      region: "China Xian 1980 Survey Grid",
      proj_str,
    }
  }
  if code >= 26901 && code <= 26923 {
    let z = code - 26900
    return {
      code,
      name: "NAD83 / UTM zone \{z}N",
      region: "North America (Zone \{z}N)",
      proj_str,
    }
  }
  if code >= 25828 && code <= 25838 {
    let z = code - 25800
    return {
      code,
      name: "ETRS89 / UTM zone \{z}N",
      region: "Europe (Zone \{z}N)",
      proj_str,
    }
  }
  if code >= 28348 && code <= 28358 {
    let z = code - 28300
    return {
      code,
      name: "GDA94 / MGA zone \{z}",
      region: "Australia (MGA Zone \{z})",
      proj_str,
    }
  }
  if code >= 7848 && code <= 7858 {
    let z = code - 7800
    return {
      code,
      name: "GDA2020 / MGA zone \{z}",
      region: "Australia (GDA2020 Zone \{z})",
      proj_str,
    }
  }
  if code >= 31977 && code <= 31985 {
    let z = code - 31960
    return {
      code,
      name: "SIRGAS 2000 / UTM zone \{z}S",
      region: "South America / Brazil (Zone \{z}S)",
      proj_str,
    }
  }
  if (code >= 2443 && code <= 2461) || (code >= 6669 && code <= 6687) {
    let idx = if code >= 6669 { code - 6668 } else { code - 2442 }
    let tag = if code >= 6669 { "JGD2011" } else { "JGD2000" }
    return {
      code,
      name: "\{tag} / Japan Plane Rectangular CS Zone \{idx}",
      region: "Japan National Survey Grid (Zone \{idx})",
      proj_str,
    }
  }
  let (name, region) = match code {
    4326 => ("WGS 84 (Geographic Lon/Lat)", "Global GPS / GeoJSON")
    3857 | 900913 =>
      ("WGS 84 / Pseudo-Mercator (WebMercator)", "Global Web Maps")
    4490 =>
      (
        "China Geodetic Coordinate System 2000 (CGCS2000)", "China National Geographic",
      )
    4214 => ("Beijing 1954 (Geographic)", "China Historical Datum")
    4610 => ("Xian 1980 (Geographic)", "China Historical Datum")
    4269 => ("NAD83 (Geographic)", "North America")
    4258 => ("ETRS89 (Geographic)", "Europe")
    3395 => ("WGS 84 / World Mercator (Ellipsoidal)", "Global Nautical")
    4087 => ("WGS 84 / World Equidistant Cylindrical", "Global Plate Carree")
    6933 =>
      (
        "WGS 84 / NSIDC EASE-Grid 2.0 Global (CEA)", "Global Equal-Area Satellite",
      )
    8857 => ("WGS 84 / Equal Earth Greenwich", "Global Thematic Equal-Area")
    27700 => ("OSGB36 / British National Grid", "United Kingdom")
    3035 => ("ETRS89-extended / LAEA Europe", "Europe Statistical Grid")
    5070 => ("NAD83 / Conus Albers", "United States (CONUS Equal-Area)")
    3978 => ("NAD83 / Canada Atlas Lambert", "Canada National Atlas")
    2154 => ("RGF93 v1 / Lambert-93", "France National Grid")
    28992 => ("Amersfoort / RD New (Oblique Stereographic)", "Netherlands")
    2326 => ("Hong Kong 1980 Grid System", "China — Hong Kong")
    3825 => ("TWD97 / TM2 zone 119 (Penghu/Kinmen)", "China — Taiwan Strait")
    3826 => ("TWD97 / TM2 zone 121 (Taiwan Island)", "China — Taiwan")
    5179 => ("Korea 2000 / Unified CS", "Korea")
    3414 => ("SVY21 / Singapore TM", "Singapore")
    3031 =>
      ("WGS 84 / Antarctic Polar Stereographic", "Antarctica / South Pole")
    3413 =>
      (
        "WGS 84 / NSIDC Sea Ice Polar Stereographic North", "Arctic / North Pole",
      )
    3995 => ("WGS 84 / Arctic Polar Stereographic", "Arctic / North Pole")
    32661 =>
      (
        "WGS 84 / UPS North (Universal Polar Stereographic)", "North Polar (>84°N)",
      )
    32761 =>
      (
        "WGS 84 / UPS South (Universal Polar Stereographic)", "South Polar (<80°S)",
      )
    3574 => ("WGS 84 / North Pole LAEA Atlantic", "Arctic Equal-Area")
    3409 => ("NSIDC EASE-Grid South (LAEA)", "Antarctica Equal-Area")
    _ => ("EPSG:\{code}", "Regional / National")
  }
  { code, name, region, proj_str, }
}

///|
/// Return all supported EPSG codes in curated discovery order (flagship global & national CRSs first,
/// followed by China CGCS2000, WGS84 UTM, Japan, Europe, Americas, Australia, and historical grids).
pub fn list_supported_epsg() -> Array[Int32] {
  let codes : Array[Int32] = [
    4326, 3857, 4490, 8857, 6933, 3395, 4087, 5070, 3035, 3978, 2154, 27700, 28992,
    2326, 3826, 3825, 5179, 3414, 3413, 3995, 3031, 32661, 32761, 3574, 3409, 4269,
    4258, 4214, 4610, 4283, 4612, 6668, 7844,
  ]
  for c = 4513; c <= 4554; c = c + 1 {
    codes.push(c)
  }
  for c = 4491; c <= 4512; c = c + 1 {
    codes.push(c)
  }
  for c = 32601; c <= 32660; c = c + 1 {
    codes.push(c)
  }
  for c = 32701; c <= 32760; c = c + 1 {
    codes.push(c)
  }
  for c = 6669; c <= 6687; c = c + 1 {
    codes.push(c)
  }
  for c = 25828; c <= 25838; c = c + 1 {
    codes.push(c)
  }
  for c = 26901; c <= 26923; c = c + 1 {
    codes.push(c)
  }
  for c = 7848; c <= 7858; c = c + 1 {
    codes.push(c)
  }
  for c = 28348; c <= 28358; c = c + 1 {
    codes.push(c)
  }
  for c = 31977; c <= 31985; c = c + 1 {
    codes.push(c)
  }
  for c = 2443; c <= 2461; c = c + 1 {
    codes.push(c)
  }
  for c = 2401; c <= 2442; c = c + 1 {
    codes.push(c)
  }
  for c = 21413; c <= 21423; c = c + 1 {
    codes.push(c)
  }
  for c = 21473; c <= 21483; c = c + 1 {
    codes.push(c)
  }
  for c = 2327; c <= 2390; c = c + 1 {
    codes.push(c)
  }
  codes
}

///|
/// Search the built-in 450+ EPSG catalog by code, name, region, or PROJ keyword.
pub fn search_epsg(query : String, limit~ : Int32 = 25) -> Array[EpsgInfo] {
  let max_n = if limit < 1 { 1 } else if limit > 200 { 200 } else { limit }
  let q = query.trim().to_owned().to_lower()
  let all = list_supported_epsg()
  let out : Array[EpsgInfo] = []
  for i = 0; i < all.length(); i = i + 1 {
    if out.length() >= max_n {
      break
    }
    let code = all[i]
    let info : EpsgInfo? = Some(describe_epsg(code)) catch { _ => None }
    match info {
      Some(entry) =>
        if q == "" {
          out.push(entry)
        } else {
          let code_s = "epsg:\{entry.code}"
          let hay = "\{code_s} \{entry.name} \{entry.region} \{entry.proj_str}".to_lower()
          if hay.contains(q) {
            out.push(entry)
          }
        }
      None => ()
    }
  }
  out
}

///|
/// Recommend suitable local, regional, and global EPSG CRSs for a given WGS84 `(lon_deg, lat_deg)`.
pub fn recommend_epsg_for_lonlat(
  lon_deg : Double,
  lat_deg : Double,
) -> Array[EpsgInfo] {
  let codes : Array[Int32] = []
  let push_unique = (c : Int32) => if !codes.contains(c) { codes.push(c) }

  // Polar zones first when |lat| >= 75
  if lat_deg > 84.0 {
    push_unique(32661)
    push_unique(3995)
    push_unique(3413)
  } else if lat_deg < -80.0 {
    push_unique(32761)
    push_unique(3031)
    push_unique(3409)
  }

  // China CGCS2000 3-degree &regional special zones
  if lon_deg >= 73.5 && lon_deg <= 136.5 && lat_deg >= 16.0 && lat_deg <= 54.5 {
    let z3_pref : Int32? = Some(cgcs2000_3deg_epsg(lon_deg, true)) catch {
      _ => None
    }
    let z3_nopref : Int32? = Some(cgcs2000_3deg_epsg(lon_deg, false)) catch {
      _ => None
    }
    match z3_pref {
      Some(c) => push_unique(c)
      None => ()
    }
    match z3_nopref {
      Some(c) => push_unique(c)
      None => ()
    }
    if lon_deg >= 113.7 &&
      lon_deg <= 114.6 &&
      lat_deg >= 22.1 &&
      lat_deg <= 22.6 {
      push_unique(2326)
    }
    if lon_deg >= 119.8 &&
      lon_deg <= 122.3 &&
      lat_deg >= 21.8 &&
      lat_deg <= 25.5 {
      push_unique(3826)
    }
  }

  // Standard WGS84 UTM zone
  let utm : Int32? = Some(utm_epsg_for_lonlat(lon_deg, lat_deg)) catch {
    _ => None
  }
  match utm {
    Some(c) => push_unique(c)
    None => ()
  }

  // Regional / Continental presets
  if lon_deg >= -126.0 && lon_deg <= -66.0 && lat_deg >= 24.0 && lat_deg <= 50.0 {
    push_unique(5070)
  }
  if lon_deg >= -141.0 && lon_deg <= -52.0 && lat_deg >= 42.0 && lat_deg <= 84.0 {
    push_unique(3978)
  }
  if lon_deg >= -11.0 && lon_deg <= 35.0 && lat_deg >= 35.0 && lat_deg <= 72.0 {
    push_unique(3035)
    if lon_deg >= -5.0 && lon_deg <= 9.0 && lat_deg >= 41.0 && lat_deg <= 51.5 {
      push_unique(2154)
    }
    if lon_deg >= -8.0 && lon_deg <= 2.0 && lat_deg >= 49.8 && lat_deg <= 61.0 {
      push_unique(27700)
    }
  }
  if lon_deg >= 128.0 && lon_deg <= 146.0 && lat_deg >= 30.0 && lat_deg <= 46.0 {
    push_unique(6677)
  }

  // Universal global thematic & web maps
  push_unique(8857)
  push_unique(3857)

  let out : Array[EpsgInfo] = []
  for i = 0; i < codes.length(); i = i + 1 {
    let info : EpsgInfo? = Some(describe_epsg(codes[i])) catch { _ => None }
    match info {
      Some(e) => out.push(e)
      None => ()
    }
  }
  out
}
