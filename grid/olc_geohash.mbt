///|
const OLC_ALPHABET : String = "23456789CFGHJMPQRVWX"

///|
/// Encode WGS84 `(lon_deg, lat_deg)` into a Google Plus Code (Open Location Code).
/// Default `code_len=10` produces a standard 10-character code (e.g. `"8P5RWC5W+PX"`, ~14m x 14m);
/// `code_len=11` adds a 4x5 subgrid character (~3m x 3m).
pub fn olc_encode(
  lon_deg : Double,
  lat_deg : Double,
  code_len~ : Int32 = 10,
) -> String raise @types.ProjError {
  if code_len < 2 || (code_len < 10 && code_len % 2 != 0) || code_len > 15 {
    raise @types.ProjError::InvalidParameter(
      "OLC code_len must be even (2..10) or 11..15",
    )
  }
  let mut lat = lat_deg
  if lat < -90.0 {
    lat = -90.0
  } else if lat >= 90.0 {
    lat = 89.999999
  }
  let lon = wrap_lon_180(lon_deg)

  // Shift to positive [0, 180] and [0, 360]
  let adj_lat = lat + 90.0
  let adj_lon = lon + 180.0

  // Integer arithmetic in 1/8000 degree units (20^3 * 4^5 / ...):
  // Standard OLC pair precision = 1/8000 deg (for 10 chars), grid precision adds 5^5 lat x 4^5 lon
  let pair_steps = if code_len < 10 { code_len / 2 } else { 5 }
  let res_vals = [20.0, 1.0, 0.05, 0.0025, 0.000125]
  let mut rem_lat = adj_lat
  let mut rem_lon = adj_lon
  let buf = StringBuilder()
  for i = 0; i < pair_steps; i = i + 1 {
    let r = res_vals[i]
    let d_lat = (rem_lat / r).floor().to_int()
    let d_lon = (rem_lon / r).floor().to_int()
    let cl_lat = if d_lat > 19 { 19 } else if d_lat < 0 { 0 } else { d_lat }
    let cl_lon = if d_lon > 19 { 19 } else if d_lon < 0 { 0 } else { d_lon }
    buf.write_char(str_char_at(OLC_ALPHABET, cl_lat))
    buf.write_char(str_char_at(OLC_ALPHABET, cl_lon))
    rem_lat = rem_lat - cl_lat.to_double() * r
    rem_lon = rem_lon - cl_lon.to_double() * r
    if i == 3 {
      buf.write_char('+')
    }
  }
  if pair_steps < 4 {
    let mut pad = 8 - pair_steps * 2
    while pad > 0 {
      buf.write_char('0')
      pad = pad - 1
    }
    buf.write_char('+')
  } else if code_len == 8 {
    // '+' already written at i == 3
    ()
  }
  if code_len > 10 {
    let mut lat_res = 0.000125
    let mut lon_res = 0.000125
    for _g = 10; _g < code_len; _g = _g + 1 {
      lat_res = lat_res / 5.0
      lon_res = lon_res / 4.0
      let r_idx = (rem_lat / lat_res).floor().to_int()
      let c_idx = (rem_lon / lon_res).floor().to_int()
      let rr = if r_idx > 4 { 4 } else if r_idx < 0 { 0 } else { r_idx }
      let cc = if c_idx > 3 { 3 } else if c_idx < 0 { 0 } else { c_idx }
      let digit = rr * 4 + cc
      buf.write_char(str_char_at(OLC_ALPHABET, digit))
      rem_lat = rem_lat - rr.to_double() * lat_res
      rem_lon = rem_lon - cc.to_double() * lon_res
    }
  }
  buf.to_string()
}

///|
/// Decode a full Google Plus Code (Open Location Code) into its geographic `GridBBox`.
pub fn olc_decode(raw : String) -> GridBBox raise @types.ProjError {
  let cleaned = StringBuilder()
  let mut plus_pos = -1
  let mut idx = 0
  for c in raw.to_upper() {
    if c == ' ' || c == '\t' {
      continue
    }
    if c == '+' {
      plus_pos = idx
    } else if c != '0' {
      cleaned.write_char(c)
    }
    idx = idx + 1
  }
  if plus_pos != 8 {
    raise @types.ProjError::ParseError(
      "full OLC Plus Code must have '+' at index 8: \{raw}",
    )
  }
  let code_chars : Array[Char] = []
  for c in cleaned.to_string() {
    code_chars.push(c)
  }
  let n = code_chars.length()
  if n < 2 {
    raise @types.ProjError::ParseError("OLC code too short: \{raw}")
  }
  let res_vals = [20.0, 1.0, 0.05, 0.0025, 0.000125]
  let pair_count = if n < 10 { n / 2 } else { 5 }
  let mut lat_lo = 0.0
  let mut lon_lo = 0.0
  let mut lat_res = 20.0
  let mut lon_res = 20.0
  for i = 0; i < pair_count; i = i + 1 {
    let v_lat = str_index_of(OLC_ALPHABET, code_chars[i * 2])
    let v_lon = str_index_of(OLC_ALPHABET, code_chars[i * 2 + 1])
    if v_lat < 0 || v_lon < 0 {
      raise @types.ProjError::ParseError("invalid OLC character in: \{raw}")
    }
    lat_res = res_vals[i]
    lon_res = res_vals[i]
    lat_lo = lat_lo + v_lat.to_double() * lat_res
    lon_lo = lon_lo + v_lon.to_double() * lon_res
  }
  if n > 10 {
    for g = 10; g < n; g = g + 1 {
      let d = str_index_of(OLC_ALPHABET, code_chars[g])
      if d < 0 {
        raise @types.ProjError::ParseError("invalid OLC grid character: \{raw}")
      }
      lat_res = lat_res / 5.0
      lon_res = lon_res / 4.0
      let r_idx = d / 4
      let c_idx = d % 4
      lat_lo = lat_lo + r_idx.to_double() * lat_res
      lon_lo = lon_lo + c_idx.to_double() * lon_res
    }
  }
  let min_lat = lat_lo - 90.0
  let min_lon = lon_lo - 180.0
  let max_lat = min_lat + lat_res
  let max_lon = min_lon + lon_res
  {
    min_lon,
    min_lat,
    max_lon,
    max_lat,
    center_lon: 0.5 * (min_lon + max_lon),
    center_lat: 0.5 * (min_lat + max_lat),
  }
}

///|
const GEOHASH_BASE32 : String = "0123456789bcdefghjkmnpqrstuvwxyz"

///|
/// Encode WGS84 `(lon_deg, lat_deg)` into a base-32 Geohash string of length `precision` (1..12).
pub fn geohash_encode(
  lon_deg : Double,
  lat_deg : Double,
  precision~ : Int32 = 7,
) -> String raise @types.ProjError {
  if precision < 1 || precision > 12 {
    raise @types.ProjError::InvalidParameter(
      "Geohash precision must be between 1 and 12",
    )
  }
  let mut lon_min = -180.0
  let mut lon_max = 180.0
  let mut lat_min = -90.0
  let mut lat_max = 90.0
  let mut is_lon = true
  let mut bit = 0
  let mut ch = 0
  let buf = StringBuilder()
  let mut len = 0
  while len < precision {
    if is_lon {
      let mid = 0.5 * (lon_min + lon_max)
      if lon_deg >= mid {
        ch = (ch << 1) | 1
        lon_min = mid
      } else {
        ch = ch << 1
        lon_max = mid
      }
    } else {
      let mid = 0.5 * (lat_min + lat_max)
      if lat_deg >= mid {
        ch = (ch << 1) | 1
        lat_min = mid
      } else {
        ch = ch << 1
        lat_max = mid
      }
    }
    is_lon = !is_lon
    bit = bit + 1
    if bit == 5 {
      buf.write_char(str_char_at(GEOHASH_BASE32, ch))
      len = len + 1
      bit = 0
      ch = 0
    }
  }
  buf.to_string()
}

///|
/// Decode a base-32 Geohash string into its geographic `GridBBox`.
pub fn geohash_decode(hash : String) -> GridBBox raise @types.ProjError {
  if hash.length() == 0 {
    raise @types.ProjError::ParseError("empty Geohash string")
  }
  let mut lon_min = -180.0
  let mut lon_max = 180.0
  let mut lat_min = -90.0
  let mut lat_max = 90.0
  let mut is_lon = true
  for c in hash.to_lower() {
    let val = str_index_of(GEOHASH_BASE32, c)
    if val < 0 {
      raise @types.ProjError::ParseError("invalid Geohash char: \{c}")
    }
    for shift = 4; shift >= 0; shift = shift - 1 {
      let bit = (val >> shift) & 1
      if is_lon {
        let mid = 0.5 * (lon_min + lon_max)
        if bit == 1 {
          lon_min = mid
        } else {
          lon_max = mid
        }
      } else {
        let mid = 0.5 * (lat_min + lat_max)
        if bit == 1 {
          lat_min = mid
        } else {
          lat_max = mid
        }
      }
      is_lon = !is_lon
    }
  }
  {
    min_lon: lon_min,
    min_lat: lat_min,
    max_lon: lon_max,
    max_lat: lat_max,
    center_lon: 0.5 * (lon_min + lon_max),
    center_lat: 0.5 * (lat_min + lat_max),
  }
}

///|
fn wrap_lon_180(lon : Double) -> Double {
  if lon.is_nan() || lon.is_inf() {
    return 0.0
  }
  let mut x = lon - 360.0 * ((lon + 180.0) / 360.0).floor()
  if x >= 180.0 {
    x = x - 360.0
  } else if x < -180.0 {
    x = x + 360.0
  }
  x
}

///|
/// Return the 8 neighboring Geohash cells in clockwise order: `[N, NE, E, SE, S, SW, W, NW]`.
pub fn geohash_neighbors(hash : String) -> Array[String] raise @types.ProjError {
  let b = geohash_decode(hash)
  let prec = hash.length()
  let dlat = b.max_lat - b.min_lat
  let dlon = b.max_lon - b.min_lon
  let dirs = [
    (0.0, 1.0),
    (1.0, 1.0),
    (1.0, 0.0),
    (1.0, -1.0),
    (0.0, -1.0),
    (-1.0, -1.0),
    (-1.0, 0.0),
    (-1.0, 1.0),
  ]
  let out : Array[String] = []
  for i = 0; i < dirs.length(); i = i + 1 {
    let (dx, dy) = dirs[i]
    let n_lon = wrap_lon_180(b.center_lon + dx * dlon)
    let mut n_lat = b.center_lat + dy * dlat
    if n_lat > 89.999999 {
      n_lat = 89.999999
    } else if n_lat < -89.999999 {
      n_lat = -89.999999
    }
    out.push(geohash_encode(n_lon, n_lat, precision=prec))
  }
  out
}
