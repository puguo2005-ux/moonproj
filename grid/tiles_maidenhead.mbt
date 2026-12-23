///|
/// Slippy Web Map Tile coordinate (`z/x/y`, WebMercator / OSM / Mapbox standard).
#derive(Debug, Eq)
pub(all) struct TileXYZ {
  z : Int32
  x : Int32
  y : Int32
}

///|
/// Convert WGS84 `(lon_deg, lat_deg)` to Web Mercator slippy tile `(z, x, y)`.
pub fn lonlat_to_tile(
  lon_deg : Double,
  lat_deg : Double,
  zoom : Int32,
) -> TileXYZ raise @types.ProjError {
  if zoom < 0 || zoom > 28 {
    raise @types.ProjError::InvalidParameter("tile zoom must be in 0..28")
  }
  let max_lat = 85.05112878
  let lat = if lat_deg > max_lat {
    max_lat
  } else if lat_deg < -max_lat {
    -max_lat
  } else {
    lat_deg
  }
  let n = @math.pow(2.0, zoom.to_double())
  let mut x = ((lon_deg + 180.0) / 360.0 * n).floor().to_int()
  let lat_rad = @types.deg_to_rad(lat)
  let mut y = ((
      1.0 - @math.ln(@math.tan(lat_rad) + 1.0 / @math.cos(lat_rad)) / @types.PI
    ) /
    2.0 *
    n)
    .floor()
    .to_int()
  let max_idx = n.to_int() - 1
  if x < 0 {
    x = 0
  } else if x > max_idx {
    x = max_idx
  }
  if y < 0 {
    y = 0
  } else if y > max_idx {
    y = max_idx
  }
  { z: zoom, x, y, }
}

///|
/// Convert a Web Mercator slippy tile `(z, x, y)` into its WGS84 `GridBBox`.
pub fn tile_to_bbox(tile : TileXYZ) -> GridBBox {
  let n = @math.pow(2.0, tile.z.to_double())
  let min_lon = tile.x.to_double() / n * 360.0 - 180.0
  let max_lon = (tile.x + 1).to_double() / n * 360.0 - 180.0
  let max_lat = @types.rad_to_deg(
    @math.atan(@math.sinh(@types.PI * (1.0 - 2.0 * tile.y.to_double() / n))),
  )
  let min_lat = @types.rad_to_deg(
    @math.atan(
      @math.sinh(@types.PI * (1.0 - 2.0 * (tile.y + 1).to_double() / n)),
    ),
  )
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
/// Convert a `TileXYZ` to a Bing Maps Quadkey string.
pub fn tile_to_quadkey(tile : TileXYZ) -> String {
  let buf = StringBuilder()
  let mut i = tile.z
  while i > 0 {
    let mut digit = 0
    let mask = 1 << (i - 1)
    if (tile.x & mask) != 0 {
      digit = digit + 1
    }
    if (tile.y & mask) != 0 {
      digit = digit + 2
    }
    buf.write_string(digit.to_string())
    i = i - 1
  }
  buf.to_string()
}

///|
/// Convert a Bing Maps Quadkey string back to `TileXYZ`.
pub fn quadkey_to_tile(qk : String) -> TileXYZ raise @types.ProjError {
  let z = qk.length()
  let mut x = 0
  let mut y = 0
  let mut i = z
  for c in qk {
    let mask = 1 << (i - 1)
    match c {
      '0' => ()
      '1' => x = x | mask
      '2' => y = y | mask
      '3' => {
        x = x | mask
        y = y | mask
      }
      _ => raise @types.ProjError::ParseError("invalid quadkey digit: \{c}")
    }
    i = i - 1
  }
  { z, x, y, }
}

///|
/// Encode WGS84 `(lon_deg, lat_deg)` into a Maidenhead amateur radio grid locator
/// (`precision` = 2, 4, 6, or 8 characters, e.g. `"OM89ev"` for Beijing).
pub fn maidenhead_encode(
  lon_deg : Double,
  lat_deg : Double,
  precision~ : Int32 = 6,
) -> String raise @types.ProjError {
  if precision != 2 && precision != 4 && precision != 6 && precision != 8 {
    raise @types.ProjError::InvalidParameter(
      "Maidenhead precision must be 2, 4, 6, or 8",
    )
  }
  let adj_lon = lon_deg + 180.0
  let adj_lat = lat_deg + 90.0
  if adj_lon < 0.0 || adj_lon >= 360.0 || adj_lat < 0.0 || adj_lat >= 180.0 {
    raise @types.ProjError::OutOfDomain(
      "coordinates outside [-180,180)x[-90,90)",
    )
  }
  let buf = StringBuilder()
  let f_lon = (adj_lon / 20.0).floor().to_int()
  let f_lat = (adj_lat / 10.0).floor().to_int()
  buf.write_char(Int32::unsafe_to_char(65 + f_lon))
  buf.write_char(Int32::unsafe_to_char(65 + f_lat))
  if precision >= 4 {
    let r_lon = adj_lon - f_lon.to_double() * 20.0
    let r_lat = adj_lat - f_lat.to_double() * 10.0
    let s_lon = (r_lon / 2.0).floor().to_int()
    let s_lat = r_lat.floor().to_int()
    buf.write_char(Int32::unsafe_to_char(48 + s_lon))
    buf.write_char(Int32::unsafe_to_char(48 + s_lat))
    if precision >= 6 {
      let r2_lon = r_lon - s_lon.to_double() * 2.0
      let r2_lat = r_lat - s_lat.to_double()
      let ss_lon = (r2_lon * 12.0).floor().to_int()
      let ss_lat = (r2_lat * 24.0).floor().to_int()
      buf.write_char(Int32::unsafe_to_char(97 + ss_lon))
      buf.write_char(Int32::unsafe_to_char(97 + ss_lat))
      if precision == 8 {
        let r3_lon = r2_lon * 12.0 - ss_lon.to_double()
        let r3_lat = r2_lat * 24.0 - ss_lat.to_double()
        let e_lon = (r3_lon * 10.0).floor().to_int()
        let e_lat = (r3_lat * 10.0).floor().to_int()
        buf.write_char(Int32::unsafe_to_char(48 + e_lon))
        buf.write_char(Int32::unsafe_to_char(48 + e_lat))
      }
    }
  }
  buf.to_string()
}

///|
/// Decode a Maidenhead locator (2, 4, 6, or 8 chars) into its geographic `GridBBox`.
pub fn maidenhead_decode(raw : String) -> GridBBox raise @types.ProjError {
  let chars : Array[Char] = []
  for c in raw.trim().to_owned() {
    chars.push(c)
  }
  let n = chars.length()
  if n != 2 && n != 4 && n != 6 && n != 8 {
    raise @types.ProjError::ParseError(
      "Maidenhead locator must have 2, 4, 6, or 8 characters: \{raw}",
    )
  }
  let f_lon = chars[0].to_int() - 65
  let f_lat = chars[1].to_int() - 65
  if f_lon < 0 || f_lon > 17 || f_lat < 0 || f_lat > 17 {
    raise @types.ProjError::ParseError("invalid Maidenhead field: \{raw}")
  }
  let mut lon = f_lon.to_double() * 20.0 - 180.0
  let mut lat = f_lat.to_double() * 10.0 - 90.0
  let mut dlon = 20.0
  let mut dlat = 10.0
  if n >= 4 {
    let s_lon = chars[2].to_int() - 48
    let s_lat = chars[3].to_int() - 48
    lon = lon + s_lon.to_double() * 2.0
    lat = lat + s_lat.to_double()
    dlon = 2.0
    dlat = 1.0
  }
  if n >= 6 {
    let c4 = chars[4].to_int()
    let c5 = chars[5].to_int()
    let ss_lon = if c4 >= 97 { c4 - 97 } else { c4 - 65 }
    let ss_lat = if c5 >= 97 { c5 - 97 } else { c5 - 65 }
    dlon = 2.0 / 24.0
    dlat = 1.0 / 24.0
    lon = lon + ss_lon.to_double() * dlon
    lat = lat + ss_lat.to_double() * dlat
  }
  if n == 8 {
    let e_lon = chars[6].to_int() - 48
    let e_lat = chars[7].to_int() - 48
    dlon = dlon / 10.0
    dlat = dlat / 10.0
    lon = lon + e_lon.to_double() * dlon
    lat = lat + e_lat.to_double() * dlat
  }
  {
    min_lon: lon,
    min_lat: lat,
    max_lon: lon + dlon,
    max_lat: lat + dlat,
    center_lon: lon + 0.5 * dlon,
    center_lat: lat + 0.5 * dlat,
  }
}
