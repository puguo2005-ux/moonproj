///|
fn read_i32_be(b : Bytes, off : Int32) -> Int32 {
  (b[off].to_int() << 24) |
  (b[off + 1].to_int() << 16) |
  (b[off + 2].to_int() << 8) |
  b[off + 3].to_int()
}

///|
fn read_i32_le(b : Bytes, off : Int32) -> Int32 {
  b[off].to_int() |
  (b[off + 1].to_int() << 8) |
  (b[off + 2].to_int() << 16) |
  (b[off + 3].to_int() << 24)
}

///|
fn read_f64_le(b : Bytes, off : Int32) -> Double {
  let lo : UInt64 = b[off].to_int().to_uint64() |
    (b[off + 1].to_int().to_uint64() << 8) |
    (b[off + 2].to_int().to_uint64() << 16) |
    (b[off + 3].to_int().to_uint64() << 24)
  let hi : UInt64 = b[off + 4].to_int().to_uint64() |
    (b[off + 5].to_int().to_uint64() << 8) |
    (b[off + 6].to_int().to_uint64() << 16) |
    (b[off + 7].to_int().to_uint64() << 24)
  (lo | (hi << 32)).reinterpret_as_double()
}

///|
fn push_i32_be(buf : Array[Byte], v : Int32) -> Unit {
  buf.push(((v >> 24) & 0xFF).to_byte())
  buf.push(((v >> 16) & 0xFF).to_byte())
  buf.push(((v >> 8) & 0xFF).to_byte())
  buf.push((v & 0xFF).to_byte())
}

///|
fn push_i32_le(buf : Array[Byte], v : Int32) -> Unit {
  buf.push((v & 0xFF).to_byte())
  buf.push(((v >> 8) & 0xFF).to_byte())
  buf.push(((v >> 16) & 0xFF).to_byte())
  buf.push(((v >> 24) & 0xFF).to_byte())
}

///|
fn push_f64_le(buf : Array[Byte], v : Double) -> Unit {
  let bits = v.reinterpret_as_uint64()
  for i = 0; i < 8; i = i + 1 {
    buf.push(((bits >> (i * 8)) & 0xFFUL).to_int().to_byte())
  }
}

///|
/// Decode a standard Base64 string into `Bytes` (zero dependencies).
pub fn decode_base64(input : String) -> Bytes raise @types.ProjError {
  fn val_of(c : UInt16) -> Int32 {
    let v = c.to_int()
    if v >= 65 && v <= 90 {
      v - 65
    } else if v >= 97 && v <= 122 {
      v - 97 + 26
    } else if v >= 48 && v <= 57 {
      v - 48 + 52
    } else if v == 43 || v == 45 {
      62
    } else if v == 47 || v == 95 {
      63
    } else {
      -1
    }
  }

  let out : Array[Byte] = []
  let mut acc = 0
  let mut bits = 0
  for i = 0; i < input.length(); i = i + 1 {
    let ch = input[i]
    if ch == '=' || ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' {
      continue
    }
    let v = val_of(ch)
    if v < 0 {
      raise @types.ProjError::ParseError(
        "invalid base64 character at index \{i}",
      )
    }
    acc = (acc << 6) | v
    bits = bits + 6
    if bits >= 8 {
      bits = bits - 8
      out.push(((acc >> bits) & 0xFF).to_byte())
    }
  }
  Bytes::from_array(out)
}

///|
/// Encode `Bytes` to a standard Base64 string (zero dependencies).
pub fn encode_base64(bytes : Bytes) -> String {
  let alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  let buf = StringBuilder()
  let n = bytes.length()
  let mut i = 0
  while i < n {
    let b0 = bytes[i].to_int()
    let has1 = i + 1 < n
    let has2 = i + 2 < n
    let b1 = if has1 { bytes[i + 1].to_int() } else { 0 }
    let b2 = if has2 { bytes[i + 2].to_int() } else { 0 }
    let triple = (b0 << 16) | (b1 << 8) | b2
    buf.write_char(Int32::unsafe_to_char(alpha[(triple >> 18) & 63].to_int()))
    buf.write_char(Int32::unsafe_to_char(alpha[(triple >> 12) & 63].to_int()))
    if has1 {
      buf.write_char(Int32::unsafe_to_char(alpha[(triple >> 6) & 63].to_int()))
    } else {
      buf.write_char('=')
    }
    if has2 {
      buf.write_char(Int32::unsafe_to_char(alpha[triple & 63].to_int()))
    } else {
      buf.write_char('=')
    }
    i = i + 3
  }
  buf.to_string()
}

///|
fn read_poly_parts(
  bytes : Bytes,
  payload_start : Int32,
  payload_end : Int32,
  has_z : Bool,
) -> Array[Array[VecPoint]] raise @types.ProjError {
  // Layout after 4-byte shape_type:
  // 32 bytes bbox, 4 bytes num_parts, 4 bytes num_points, parts[num_parts], points[num_points]
  if payload_start + 44 > payload_end {
    raise @types.ProjError::ParseError(
      "truncated Shapefile PolyLine/Polygon record",
    )
  }
  let num_parts = read_i32_le(bytes, payload_start + 36)
  let num_points = read_i32_le(bytes, payload_start + 40)
  if num_parts < 0 || num_points < 0 {
    raise @types.ProjError::ParseError("negative Shapefile part or point count")
  }
  let parts_off = payload_start + 44
  let pts_off = parts_off + num_parts * 4
  let pts_end = pts_off + num_points * 16
  if pts_end > payload_end {
    raise @types.ProjError::ParseError(
      "Shapefile vertex array exceeds record length",
    )
  }
  let part_starts : Array[Int32] = []
  for i = 0; i < num_parts; i = i + 1 {
    part_starts.push(read_i32_le(bytes, parts_off + i * 4))
  }
  let z_arr_off = pts_end + 16 // after Zmin(8) + Zmax(8)
  let can_read_z = has_z && z_arr_off + num_points * 8 <= payload_end

  let rings : Array[Array[VecPoint]] = []
  for p = 0; p < num_parts; p = p + 1 {
    let s = part_starts[p]
    let e = if p + 1 < num_parts { part_starts[p + 1] } else { num_points }
    if s < 0 || e < s || e > num_points {
      continue
    }
    let ring : Array[VecPoint] = []
    for k = s; k < e; k = k + 1 {
      let x = read_f64_le(bytes, pts_off + k * 16)
      let y = read_f64_le(bytes, pts_off + k * 16 + 8)
      let z = if can_read_z {
        Some(read_f64_le(bytes, z_arr_off + k * 8))
      } else {
        None
      }
      ring.push({ x, y, z, })
    }
    if ring.length() > 0 {
      rings.push(ring)
    }
  }
  rings
}

///|
/// Parse an ESRI Shapefile binary `.shp` file (with optional accompanying `.prj` WKT1 string).
/// Supports Null (0), Point/PointZ/PointM (1/11/21), PolyLine/Z/M (3/13/23),
/// Polygon/Z/M (5/15/25), and MultiPoint/Z/M (8/18/28).
pub fn parse_shapefile(
  bytes : Bytes,
  prj_wkt~ : String = "",
) -> VectorDataset raise @types.ProjError {
  if bytes.length() < 100 {
    raise @types.ProjError::ParseError(
      "ESRI Shapefile too short (< 100-byte main header)",
    )
  }
  let file_code = read_i32_be(bytes, 0)
  if file_code != 9994 {
    raise @types.ProjError::ParseError(
      "invalid ESRI Shapefile magic code \{file_code} (expected 9994)",
    )
  }
  let version = read_i32_le(bytes, 28)
  if version != 1000 {
    raise @types.ProjError::ParseError(
      "unsupported ESRI Shapefile version \{version} (expected 1000)",
    )
  }
  let file_len_bytes = read_i32_be(bytes, 24) * 2
  let limit = if file_len_bytes >= 100 && file_len_bytes <= bytes.length() {
    file_len_bytes
  } else {
    bytes.length()
  }

  // Validate accompanying .prj WKT1 if provided
  let crs_hint = if prj_wkt.trim().to_owned() != "" {
    let trimmed = prj_wkt.trim().to_owned()
    ignore(@moonproj.CRS::from_str(trimmed))
    trimmed
  } else {
    "EPSG:4326"
  }

  let features : Array[VecFeature] = []
  let mut pos = 100
  while pos + 8 <= limit {
    let rec_num = read_i32_be(bytes, pos)
    let content_words = read_i32_be(bytes, pos + 4)
    let content_bytes = content_words * 2
    let rec_start = pos + 8
    let rec_end = rec_start + content_bytes
    if content_bytes < 4 || rec_end > limit {
      break
    }
    let stype = read_i32_le(bytes, rec_start)
    match stype {
      0 => () // Null Shape
      1 | 11 | 21 =>
        // Point / PointZ / PointM
        if rec_start + 20 <= rec_end {
          let x = read_f64_le(bytes, rec_start + 4)
          let y = read_f64_le(bytes, rec_start + 12)
          let z = if stype == 11 && rec_start + 28 <= rec_end {
            Some(read_f64_le(bytes, rec_start + 20))
          } else {
            None
          }
          features.push({
            name: "Shape #\{rec_num}",
            kind: "shp_point",
            geometry: Point({ x, y, z, }),
          })
        }
      3 | 13 | 23 => {
        // PolyLine / PolyLineZ / PolyLineM
        let parts = read_poly_parts(bytes, rec_start, rec_end, stype == 13)
        if parts.length() == 1 {
          features.push({
            name: "Shape #\{rec_num}",
            kind: "shp_polyline",
            geometry: LineString(parts[0]),
          })
        } else if parts.length() > 1 {
          features.push({
            name: "Shape #\{rec_num}",
            kind: "shp_polyline",
            geometry: MultiLineString(parts),
          })
        }
      }
      5 | 15 | 25 => {
        // Polygon / PolygonZ / PolygonM
        let rings = read_poly_parts(bytes, rec_start, rec_end, stype == 15)
        if rings.length() > 0 {
          features.push({
            name: "Shape #\{rec_num}",
            kind: "shp_polygon",
            geometry: Polygon(rings),
          })
        }
      }
      8 | 18 | 28 =>
        // MultiPoint / MultiPointZ / MultiPointM
        if rec_start + 40 <= rec_end {
          let num_pts = read_i32_le(bytes, rec_start + 36)
          let pts_off = rec_start + 40
          let pts_end = pts_off + num_pts * 16
          if num_pts >= 0 && pts_end <= rec_end {
            let z_off = pts_end + 16
            let has_z = stype == 18 && z_off + num_pts * 8 <= rec_end
            let pts : Array[VecPoint] = []
            for k = 0; k < num_pts; k = k + 1 {
              let x = read_f64_le(bytes, pts_off + k * 16)
              let y = read_f64_le(bytes, pts_off + k * 16 + 8)
              let z = if has_z {
                Some(read_f64_le(bytes, z_off + k * 8))
              } else {
                None
              }
              pts.push({ x, y, z, })
            }
            if pts.length() > 0 {
              features.push({
                name: "Shape #\{rec_num}",
                kind: "shp_multipoint",
                geometry: MultiPoint(pts),
              })
            }
          }
        }
      _ => ()
    }
    pos = rec_end
  }

  { format: "Shapefile", crs_hint, features, }
}

///|
fn write_poly_record_payload(
  shape_type : Int32,
  parts : Array[Array[VecPoint]],
) -> Array[Byte] {
  let rec : Array[Byte] = []
  let mut min_x = 1.0e308
  let mut min_y = 1.0e308
  let mut max_x = -1.0e308
  let mut max_y = -1.0e308
  let mut total_pts = 0
  let starts : Array[Int32] = []
  for p = 0; p < parts.length(); p = p + 1 {
    starts.push(total_pts)
    for k = 0; k < parts[p].length(); k = k + 1 {
      let pt = parts[p][k]
      if pt.x < min_x {
        min_x = pt.x
      }
      if pt.y < min_y {
        min_y = pt.y
      }
      if pt.x > max_x {
        max_x = pt.x
      }
      if pt.y > max_y {
        max_y = pt.y
      }
      total_pts = total_pts + 1
    }
  }
  if total_pts == 0 {
    min_x = 0.0
    min_y = 0.0
    max_x = 0.0
    max_y = 0.0
  }
  push_i32_le(rec, shape_type)
  push_f64_le(rec, min_x)
  push_f64_le(rec, min_y)
  push_f64_le(rec, max_x)
  push_f64_le(rec, max_y)
  push_i32_le(rec, parts.length())
  push_i32_le(rec, total_pts)
  for p = 0; p < starts.length(); p = p + 1 {
    push_i32_le(rec, starts[p])
  }
  for p = 0; p < parts.length(); p = p + 1 {
    for k = 0; k < parts[p].length(); k = k + 1 {
      push_f64_le(rec, parts[p][k].x)
      push_f64_le(rec, parts[p][k].y)
    }
  }
  rec
}

///|
/// Serialize a `VectorDataset` into a spec-compliant ESRI Shapefile binary `.shp` buffer.
/// Automatically selects shape type (`1` Point, `3` PolyLine, or `5` Polygon) from the first feature.
pub fn VectorDataset::to_shapefile_bytes(
  self : VectorDataset,
) -> Bytes raise @types.ProjError {
  if self.features.length() == 0 {
    raise @types.ProjError::InvalidParameter("cannot write empty Shapefile")
  }
  let shape_type = match self.features[0].geometry {
    Point(_) | MultiPoint(_) => 1
    LineString(_) | MultiLineString(_) => 3
    Polygon(_) | MultiPolygon(_) => 5
  }
  let body : Array[Byte] = []
  let mut rec_num = 1
  for i = 0; i < self.features.length(); i = i + 1 {
    let f = self.features[i]
    match (shape_type, f.geometry) {
      (1, Point(p)) => {
        let rec : Array[Byte] = []
        push_i32_le(rec, 1)
        push_f64_le(rec, p.x)
        push_f64_le(rec, p.y)
        push_i32_be(body, rec_num)
        push_i32_be(body, rec.length() / 2)
        for b = 0; b < rec.length(); b = b + 1 {
          body.push(rec[b])
        }
        rec_num = rec_num + 1
      }
      (1, MultiPoint(ps)) =>
        for j = 0; j < ps.length(); j = j + 1 {
          let rec : Array[Byte] = []
          push_i32_le(rec, 1)
          push_f64_le(rec, ps[j].x)
          push_f64_le(rec, ps[j].y)
          push_i32_be(body, rec_num)
          push_i32_be(body, rec.length() / 2)
          for b = 0; b < rec.length(); b = b + 1 {
            body.push(rec[b])
          }
          rec_num = rec_num + 1
        }
      (3, LineString(ps)) => {
        let rec = write_poly_record_payload(3, [ps])
        push_i32_be(body, rec_num)
        push_i32_be(body, rec.length() / 2)
        for b = 0; b < rec.length(); b = b + 1 {
          body.push(rec[b])
        }
        rec_num = rec_num + 1
      }
      (3, MultiLineString(ls)) => {
        let rec = write_poly_record_payload(3, ls)
        push_i32_be(body, rec_num)
        push_i32_be(body, rec.length() / 2)
        for b = 0; b < rec.length(); b = b + 1 {
          body.push(rec[b])
        }
        rec_num = rec_num + 1
      }
      (5, Polygon(rs)) => {
        let rec = write_poly_record_payload(5, rs)
        push_i32_be(body, rec_num)
        push_i32_be(body, rec.length() / 2)
        for b = 0; b < rec.length(); b = b + 1 {
          body.push(rec[b])
        }
        rec_num = rec_num + 1
      }
      (5, MultiPolygon(polys)) => {
        let all_rings : Array[Array[VecPoint]] = []
        for p = 0; p < polys.length(); p = p + 1 {
          for r = 0; r < polys[p].length(); r = r + 1 {
            all_rings.push(polys[p][r])
          }
        }
        let rec = write_poly_record_payload(5, all_rings)
        push_i32_be(body, rec_num)
        push_i32_be(body, rec.length() / 2)
        for b = 0; b < rec.length(); b = b + 1 {
          body.push(rec[b])
        }
        rec_num = rec_num + 1
      }
      _ => ()
    }
  }

  let st = self.stats(is_geographic=false)
  let total_bytes = 100 + body.length()
  let hdr : Array[Byte] = []
  push_i32_be(hdr, 9994) // file code
  for _u = 0; _u < 5; _u = _u + 1 {
    push_i32_be(hdr, 0)
  }
  push_i32_be(hdr, total_bytes / 2) // file length in 16-bit words
  push_i32_le(hdr, 1000) // version
  push_i32_le(hdr, shape_type)
  push_f64_le(hdr, st.min_x)
  push_f64_le(hdr, st.min_y)
  push_f64_le(hdr, st.max_x)
  push_f64_le(hdr, st.max_y)
  // Zmin, Zmax, Mmin, Mmax
  push_f64_le(hdr, 0.0)
  push_f64_le(hdr, 0.0)
  push_f64_le(hdr, 0.0)
  push_f64_le(hdr, 0.0)
  for b = 0; b < body.length(); b = b + 1 {
    hdr.push(body[b])
  }
  Bytes::from_array(hdr)
}
