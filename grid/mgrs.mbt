///|
/// Geographic bounding box and center point decoded from a spatial grid code.
#derive(Debug, Eq)
pub(all) struct GridBBox {
  min_lon : Double
  min_lat : Double
  max_lon : Double
  max_lat : Double
  center_lon : Double
  center_lat : Double
}

///|
const MGRS_BANDS : String = "CDEFGHJKLMNPQRSTUVWX"

///|
const MGRS_COLS_0 : String = "ABCDEFGH"

///|
const MGRS_COLS_1 : String = "JKLMNPQR"

///|
const MGRS_COLS_2 : String = "STUVWXYZ"

///|
const MGRS_ROWS_ODD : String = "ABCDEFGHJKLMNPQRSTUV"

///|
const MGRS_ROWS_EVEN : String = "FGHJKLMNPQRSTUVABCDE"

///|
fn str_char_at(s : String, idx : Int32) -> Char {
  let mut i = 0
  for c in s {
    if i == idx {
      return c
    }
    i = i + 1
  }
  '?'
}

///|
fn str_index_of(s : String, target : Char) -> Int32 {
  let mut i = 0
  for c in s {
    if c == target {
      return i
    }
    i = i + 1
  }
  -1
}

///|
fn mgrs_band_letter(lat_deg : Double) -> Char raise @types.ProjError {
  if lat_deg < -80.0 || lat_deg > 84.0 {
    raise @types.ProjError::OutOfDomain(
      "MGRS UTM zones cover latitudes [-80, 84]",
    )
  }
  let mut idx = ((lat_deg + 80.0) / 8.0).floor().to_int()
  if idx > 19 {
    idx = 19 // Band X spans 72N..84N
  }
  str_char_at(MGRS_BANDS, idx)
}

///|
fn pad_digits(val : Int32, width : Int32) -> String {
  let raw = val.to_string()
  let buf = StringBuilder()
  let mut rem = width - raw.length()
  while rem > 0 {
    buf.write_char('0')
    rem = rem - 1
  }
  buf.write_string(raw)
  buf.to_string()
}

///|
fn pow10_int(exp : Int32) -> Int32 {
  let mut r = 1
  for _i = 0; _i < exp; _i = _i + 1 {
    r = r * 10
  }
  r
}

///|
/// Encode WGS84 `(lon_deg, lat_deg)` into a NATO/NGA MGRS grid string
/// with `precision` digits per axis (`1`=10km, `2`=1km, `3`=100m, `4`=10m, `5`=1m).
pub fn mgrs_encode(
  lon_deg : Double,
  lat_deg : Double,
  precision~ : Int32 = 5,
) -> String raise @types.ProjError {
  if precision < 0 || precision > 5 {
    raise @types.ProjError::InvalidParameter(
      "MGRS precision must be between 0 and 5",
    )
  }
  if lon_deg < -180.0 || lon_deg > 180.0 || lat_deg < -80.0 || lat_deg > 84.0 {
    raise @types.ProjError::OutOfDomain(
      "MGRS requires lon in [-180, 180] and lat in [-80, 84]",
    )
  }
  let mut zone = ((lon_deg + 180.0) / 6.0).floor().to_int() + 1
  if zone < 1 {
    zone = 1
  } else if zone > 60 {
    zone = 60
  }
  // Norway & Svalbard special UTM zone exceptions
  if lat_deg >= 56.0 && lat_deg < 64.0 && lon_deg >= 3.0 && lon_deg < 12.0 {
    zone = 32
  } else if lat_deg >= 72.0 && lat_deg < 84.0 {
    if lon_deg >= 0.0 && lon_deg < 9.0 {
      zone = 31
    } else if lon_deg >= 9.0 && lon_deg < 21.0 {
      zone = 33
    } else if lon_deg >= 21.0 && lon_deg < 33.0 {
      zone = 35
    } else if lon_deg >= 33.0 && lon_deg < 42.0 {
      zone = 37
    }
  }
  let south = lat_deg < 0.0
  let proj_str = if south {
    "+proj=utm +zone=\{zone} +south +datum=WGS84 +units=m"
  } else {
    "+proj=utm +zone=\{zone} +datum=WGS84 +units=m"
  }
  let utm = @projections.Projection::from_params(@parser.parse_proj(proj_str))
  let xy = utm.forward_deg(lon_deg, lat_deg)

  let band = mgrs_band_letter(lat_deg)
  let east_int = xy.x.floor().to_int()
  let north_int = xy.y.floor().to_int()

  let col_idx = east_int / 100000 - 1
  let row_idx = north_int / 100000 % 20
  let col_set = match (zone - 1) % 3 {
    0 => MGRS_COLS_0
    1 => MGRS_COLS_1
    _ => MGRS_COLS_2
  }
  let row_set = if zone % 2 == 1 { MGRS_ROWS_ODD } else { MGRS_ROWS_EVEN }
  if col_idx < 0 || col_idx >= 8 {
    raise @types.ProjError::OutOfDomain("UTM easting out of MGRS column range")
  }
  let col_char = str_char_at(col_set, col_idx)
  let row_char = str_char_at(row_set, row_idx)

  let buf = StringBuilder()
  buf.write_string(zone.to_string())
  buf.write_char(band)
  buf.write_char(col_char)
  buf.write_char(row_char)
  if precision > 0 {
    let div = pow10_int(5 - precision)
    let e_rem = east_int % 100000 / div
    let n_rem = north_int % 100000 / div
    buf.write_string(pad_digits(e_rem, precision))
    buf.write_string(pad_digits(n_rem, precision))
  }
  buf.to_string()
}

///|
/// Decode an MGRS string (e.g. `"50SMK4849417864"` or `"50S MK 48494 17864"`)
/// into the WGS84 `(lon_deg, lat_deg)` center of its grid cell.
pub fn mgrs_decode(raw : String) -> @types.Coord2D raise @types.ProjError {
  // Strip whitespace and uppercase
  let chars : Array[Char] = []
  for c in raw.to_upper() {
    if c != ' ' && c != '\t' && c != '\n' && c != '\r' {
      chars.push(c)
    }
  }
  let n = chars.length()
  if n < 4 {
    raise @types.ProjError::ParseError("MGRS string too short: \{raw}")
  }
  // Parse 1- or 2-digit UTM zone
  let mut idx = 0
  let zone_buf = StringBuilder()
  while idx < n && idx < 2 {
    let code = chars[idx].to_int()
    if code >= 48 && code <= 57 {
      zone_buf.write_char(chars[idx])
      idx = idx + 1
    } else {
      break
    }
  }
  if idx == 0 || idx + 3 > n {
    raise @types.ProjError::ParseError("invalid MGRS zone prefix: \{raw}")
  }
  let zone = @string.parse_int(zone_buf.to_string()) catch {
    _ => raise @types.ProjError::ParseError("invalid MGRS zone number: \{raw}")
  }
  if zone < 1 || zone > 60 {
    raise @types.ProjError::InvalidParameter("MGRS zone out of 1..60: \{zone}")
  }
  let band_char = chars[idx]
  let band_idx = str_index_of(MGRS_BANDS, band_char)
  if band_idx < 0 {
    raise @types.ProjError::ParseError(
      "invalid MGRS latitude band: \{band_char}",
    )
  }
  let col_char = chars[idx + 1]
  let row_char = chars[idx + 2]
  let col_set = match (zone - 1) % 3 {
    0 => MGRS_COLS_0
    1 => MGRS_COLS_1
    _ => MGRS_COLS_2
  }
  let row_set = if zone % 2 == 1 { MGRS_ROWS_ODD } else { MGRS_ROWS_EVEN }
  let col_idx = str_index_of(col_set, col_char)
  let row_idx = str_index_of(row_set, row_char)
  if col_idx < 0 || row_idx < 0 {
    raise @types.ProjError::ParseError(
      "invalid MGRS 100km square letters: \{col_char}\{row_char}",
    )
  }

  let rem_len = n - (idx + 3)
  if rem_len % 2 != 0 || rem_len > 10 {
    raise @types.ProjError::ParseError(
      "MGRS numeric easting/northing must have even length 0..10: \{raw}",
    )
  }
  let prec = rem_len / 2
  let mut e_offset = 50000.0
  let mut n_offset = 50000.0
  if prec > 0 {
    let e_buf = StringBuilder()
    let n_buf = StringBuilder()
    for i = 0; i < prec; i = i + 1 {
      e_buf.write_char(chars[idx + 3 + i])
      n_buf.write_char(chars[idx + 3 + prec + i])
    }
    let e_val = @string.parse_int(e_buf.to_string()) catch {
      _ => raise @types.ProjError::ParseError("invalid MGRS easting digits")
    }
    let n_val = @string.parse_int(n_buf.to_string()) catch {
      _ => raise @types.ProjError::ParseError("invalid MGRS northing digits")
    }
    let mult = pow10_int(5 - prec).to_double()
    e_offset = (e_val.to_double() + 0.5) * mult
    n_offset = (n_val.to_double() + 0.5) * mult
  }

  let easting = (col_idx + 1).to_double() * 100000.0 + e_offset
  let south = band_idx < 10
  let proj_str = if south {
    "+proj=utm +zone=\{zone} +south +datum=WGS84 +units=m"
  } else {
    "+proj=utm +zone=\{zone} +datum=WGS84 +units=m"
  }
  let utm = @projections.Projection::from_params(@parser.parse_proj(proj_str))

  // Compute minimum UTM northing of this latitude band to resolve the 2,000 km cycle
  let min_lat_deg = -80.0 + band_idx.to_double() * 8.0
  let cm_lon = (zone - 1).to_double() * 6.0 - 180.0 + 3.0
  let min_northing = utm.forward_deg(cm_lon, min_lat_deg).y

  let mut northing = row_idx.to_double() * 100000.0 + n_offset
  if northing < min_northing - 100000.0 {
    let cycles = ((min_northing - 100000.0 - northing) / 2000000.0).ceil()
    northing = northing + cycles * 2000000.0
  }
  utm.inverse_deg(easting, northing)
}
