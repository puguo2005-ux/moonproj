///|
/// Minimal zero-dependency XML scanning helpers shared by GPX and KML parsers.
fn ascii_lower(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    if ch >= 'A' && ch <= 'Z' {
      buf.write_char(Int32::unsafe_to_char(ch.to_int() + 32))
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn find_sub(hay : String, needle : String, start : Int32) -> Int32 {
  let n = hay.length()
  let m = needle.length()
  if m == 0 {
    return start
  }
  if start < 0 || start + m > n {
    return -1
  }
  for i = start; i <= n - m; i = i + 1 {
    let mut ok = true
    for j = 0; j < m; j = j + 1 {
      if hay[i + j] != needle[j] {
        ok = false
        break
      }
    }
    if ok {
      return i
    }
  }
  -1
}

///|
fn slice_str(s : String, start : Int32, end : Int32) -> String {
  let lo = if start < 0 { 0 } else { start }
  let hi = if end > s.length() { s.length() } else { end }
  if lo >= hi {
    return ""
  }
  s[lo:hi].to_owned()
}

///|
fn unescape_xml(raw : String) -> String {
  let mut s = raw.trim().to_owned()
  if s.has_prefix("<![CDATA[") && s.has_suffix("]]>") && s.length() >= 12 {
    s = slice_str(s, 9, s.length() - 3)
  }
  s
  .replace_all(old="&amp;", new="&")
  .replace_all(old="&lt;", new="<")
  .replace_all(old="&gt;", new=">")
  .replace_all(old="&quot;", new="\"")
  .replace_all(old="&apos;", new="'")
}

///|
fn escape_xml(raw : String) -> String {
  raw
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
  .replace_all(old="\"", new="&quot;")
}

///|
/// Find all occurrences of `<tag ...>inner</tag>` or self-closing `<tag .../>`,
/// returning `(open_tag_header, inner_content)` pairs (case-insensitive tag match,
/// also matching XML namespace prefixes like `<gpx:trkpt>`).
fn find_xml_elements(xml : String, tag : String) -> Array[(String, String)] {
  let low = ascii_lower(xml)
  let tlow = ascii_lower(tag)
  let tlen = tlow.length()
  let n = low.length()
  let out : Array[(String, String)] = []
  let mut pos = 0
  while pos < n {
    let lt = find_sub(low, "<", pos)
    if lt < 0 {
      break
    }
    // Skip comments, declarations, closing tags
    if lt + 1 >= n ||
      low[lt + 1] == '/' ||
      low[lt + 1] == '?' ||
      low[lt + 1] == '!' {
      pos = lt + 1
      continue
    }
    let gt = find_sub(low, ">", lt + 1)
    if gt < 0 {
      break
    }
    // Extract tag name (allow optional namespace prefix `ns:tag`)
    let mut name_end = lt + 1
    while name_end < gt {
      let c = low[name_end]
      if c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '/' {
        break
      }
      name_end = name_end + 1
    }
    let full_name = slice_str(low, lt + 1, name_end)
    let local_name = match find_sub(full_name, ":", 0) {
      colon if colon >= 0 => slice_str(full_name, colon + 1, full_name.length())
      _ => full_name
    }
    if local_name != tlow {
      pos = lt + 1
      continue
    }
    let self_closing = gt > lt + 1 && low[gt - 1] == '/'
    let header = slice_str(xml, lt + 1, if self_closing { gt - 1 } else { gt })
    if self_closing {
      out.push((header, ""))
      pos = gt + 1
      continue
    }
    // Find matching closing tag `</full_name>` (handling nested same-name tags)
    let close_pat = "</" + full_name
    let open_pat = "<" + full_name
    let mut depth = 1
    let mut scan = gt + 1
    let mut end_idx = -1
    let mut next_pos = gt + 1
    while scan < n && depth > 0 {
      let n_lt = find_sub(low, "<", scan)
      if n_lt < 0 {
        break
      }
      if find_sub(low, close_pat, n_lt) == n_lt {
        let after = n_lt + close_pat.length()
        if after < n &&
          (
            low[after] == '>' ||
            low[after] == ' ' ||
            low[after] == '\t' ||
            low[after] == '\n'
          ) {
          depth = depth - 1
          if depth == 0 {
            end_idx = n_lt
            let cgt = find_sub(low, ">", after)
            next_pos = if cgt >= 0 { cgt + 1 } else { after + 1 }
            break
          }
        }
      } else if find_sub(low, open_pat, n_lt) == n_lt {
        let after = n_lt + open_pat.length()
        if after < n &&
          (
            low[after] == '>' ||
            low[after] == ' ' ||
            low[after] == '\t' ||
            low[after] == '\n' ||
            low[after] == '/'
          ) {
          let ogt = find_sub(low, ">", after)
          if ogt > n_lt && low[ogt - 1] != '/' {
            depth = depth + 1
          }
        }
      }
      scan = n_lt + 1
    }
    if end_idx >= 0 {
      out.push((header, slice_str(xml, gt + 1, end_idx)))
      pos = next_pos
    } else {
      pos = gt + 1
    }
  }
  ignore(tlen)
  out
}

///|
fn extract_xml_attr(header : String, attr : String) -> String? {
  let low = ascii_lower(header)
  let target = ascii_lower(attr)
  let n = low.length()
  let mut pos = 0
  while pos < n {
    let idx = find_sub(low, target, pos)
    if idx < 0 {
      return None
    }
    // Must be preceded by whitespace
    let prev_ok = idx > 0 &&
      (
        low[idx - 1] == ' ' ||
        low[idx - 1] == '\t' ||
        low[idx - 1] == '\n' ||
        low[idx - 1] == '\r'
      )
    if !prev_ok {
      pos = idx + 1
      continue
    }
    let mut p = idx + target.length()
    while p < n && (low[p] == ' ' || low[p] == '\t') {
      p = p + 1
    }
    if p >= n || low[p] != '=' {
      pos = idx + 1
      continue
    }
    p = p + 1
    while p < n && (low[p] == ' ' || low[p] == '\t') {
      p = p + 1
    }
    if p >= n {
      return None
    }
    let quote = low[p]
    if quote == '"' || quote == '\'' {
      let start = p + 1
      let mut end = start
      while end < n && low[end] != quote {
        end = end + 1
      }
      return Some(unescape_xml(slice_str(header, start, end)))
    }
    pos = idx + 1
  }
  None
}

///|
fn first_child_text(xml : String, tag : String) -> String? {
  let elems = find_xml_elements(xml, tag)
  if elems.length() == 0 {
    return None
  }
  let txt = unescape_xml(elems[0].1)
  if txt == "" {
    None
  } else {
    Some(txt)
  }
}

///|
fn parse_opt_double(s : String) -> Double? {
  let t = s.trim().to_owned()
  if t == "" {
    return None
  }
  Some(@string.parse_double(t)) catch {
    _ => None
  }
}

///|
fn parse_gpx_point(header : String, body : String) -> VecPoint? {
  match (extract_xml_attr(header, "lon"), extract_xml_attr(header, "lat")) {
    (Some(lon_s), Some(lat_s)) =>
      match (parse_opt_double(lon_s), parse_opt_double(lat_s)) {
        (Some(lon), Some(lat)) => {
          let z = match first_child_text(body, "ele") {
            Some(es) => parse_opt_double(es)
            None => None
          }
          Some({ x: lon, y: lat, z, })
        }
        _ => None
      }
    _ => None
  }
}

///|
/// Parse a GPX 1.0 / 1.1 XML document into a `VectorDataset` (waypoints `<wpt>`, tracks `<trk>`, routes `<rte>`).
pub fn parse_gpx(xml : String) -> VectorDataset raise @types.ProjError {
  if find_sub(ascii_lower(xml), "<gpx", 0) < 0 {
    raise @types.ProjError::ParseError(
      "not a valid GPX XML document (missing <gpx>)",
    )
  }
  let features : Array[VecFeature] = []

  // 1. Waypoints (<wpt>)
  let wpts = find_xml_elements(xml, "wpt")
  for i = 0; i < wpts.length(); i = i + 1 {
    let (hdr, body) = wpts[i]
    match parse_gpx_point(hdr, body) {
      Some(pt) => {
        let name = match first_child_text(body, "name") {
          Some(n) => n
          None => "Waypoint #\{i + 1}"
        }
        features.push({ name, kind: "wpt", geometry: Point(pt), })
      }
      None => ()
    }
  }

  // 2. Tracks (<trk> -> <trkseg> -> <trkpt>)
  let trks = find_xml_elements(xml, "trk")
  for i = 0; i < trks.length(); i = i + 1 {
    let (_, trk_body) = trks[i]
    let name = match first_child_text(trk_body, "name") {
      Some(n) => n
      None => "Track #\{i + 1}"
    }
    let segs = find_xml_elements(trk_body, "trkseg")
    let lines : Array[Array[VecPoint]] = []
    for s = 0; s < segs.length(); s = s + 1 {
      let pts_el = find_xml_elements(segs[s].1, "trkpt")
      let pts : Array[VecPoint] = []
      for k = 0; k < pts_el.length(); k = k + 1 {
        match parse_gpx_point(pts_el[k].0, pts_el[k].1) {
          Some(p) => pts.push(p)
          None => ()
        }
      }
      if pts.length() > 0 {
        lines.push(pts)
      }
    }
    if lines.length() == 1 {
      features.push({ name, kind: "trk", geometry: LineString(lines[0]), })
    } else if lines.length() > 1 {
      features.push({ name, kind: "trk", geometry: MultiLineString(lines), })
    }
  }

  // 3. Routes (<rte> -> <rtept>)
  let rtes = find_xml_elements(xml, "rte")
  for i = 0; i < rtes.length(); i = i + 1 {
    let (_, rte_body) = rtes[i]
    let name = match first_child_text(rte_body, "name") {
      Some(n) => n
      None => "Route #\{i + 1}"
    }
    let pts_el = find_xml_elements(rte_body, "rtept")
    let pts : Array[VecPoint] = []
    for k = 0; k < pts_el.length(); k = k + 1 {
      match parse_gpx_point(pts_el[k].0, pts_el[k].1) {
        Some(p) => pts.push(p)
        None => ()
      }
    }
    if pts.length() > 0 {
      features.push({ name, kind: "rte", geometry: LineString(pts), })
    }
  }

  if features.length() == 0 {
    raise @types.ProjError::ParseError(
      "GPX document contains no waypoints, tracks, or routes",
    )
  }
  { format: "GPX", crs_hint: "EPSG:4326", features, }
}

///|
fn write_gpx_pts(
  buf : StringBuilder,
  tag : String,
  pts : Array[VecPoint],
) -> Unit {
  for i = 0; i < pts.length(); i = i + 1 {
    let p = pts[i]
    match p.z {
      Some(z) =>
        buf.write_string(
          "      <\{tag} lat=\"\{p.y}\" lon=\"\{p.x}\"><ele>\{z}</ele></\{tag}>\n",
        )
      None =>
        buf.write_string("      <\{tag} lat=\"\{p.y}\" lon=\"\{p.x}\" />\n")
    }
  }
}

///|
/// Export a geographic `VectorDataset` as a valid GPX 1.1 XML document.
pub fn VectorDataset::to_gpx_string(self : VectorDataset) -> String {
  let buf = StringBuilder()
  buf.write_string("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n")
  buf.write_string(
    "<gpx version=\"1.1\" creator=\"moonproj\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n",
  )
  for i = 0; i < self.features.length(); i = i + 1 {
    let f = self.features[i]
    let ename = escape_xml(f.name)
    match f.geometry {
      Point(p) => {
        buf.write_string("  <wpt lat=\"\{p.y}\" lon=\"\{p.x}\">")
        match p.z {
          Some(z) => buf.write_string("<ele>\{z}</ele>")
          None => ()
        }
        buf.write_string("<name>\{ename}</name></wpt>\n")
      }
      MultiPoint(ps) =>
        for j = 0; j < ps.length(); j = j + 1 {
          let p = ps[j]
          buf.write_string("  <wpt lat=\"\{p.y}\" lon=\"\{p.x}\">")
          match p.z {
            Some(z) => buf.write_string("<ele>\{z}</ele>")
            None => ()
          }
          buf.write_string("<name>\{ename} #\{j + 1}</name></wpt>\n")
        }
      LineString(ps) => {
        buf.write_string("  <trk>\n    <name>\{ename}</name>\n    <trkseg>\n")
        write_gpx_pts(buf, "trkpt", ps)
        buf.write_string("    </trkseg>\n  </trk>\n")
      }
      MultiLineString(ls) => {
        buf.write_string("  <trk>\n    <name>\{ename}</name>\n")
        for s = 0; s < ls.length(); s = s + 1 {
          buf.write_string("    <trkseg>\n")
          write_gpx_pts(buf, "trkpt", ls[s])
          buf.write_string("    </trkseg>\n")
        }
        buf.write_string("  </trk>\n")
      }
      Polygon(rs) =>
        if rs.length() > 0 {
          buf.write_string("  <trk>\n    <name>\{ename}</name>\n    <trkseg>\n")
          write_gpx_pts(buf, "trkpt", rs[0])
          buf.write_string("    </trkseg>\n  </trk>\n")
        }
      MultiPolygon(polys) => {
        buf.write_string("  <trk>\n    <name>\{ename}</name>\n")
        for p = 0; p < polys.length(); p = p + 1 {
          if polys[p].length() > 0 {
            buf.write_string("    <trkseg>\n")
            write_gpx_pts(buf, "trkpt", polys[p][0])
            buf.write_string("    </trkseg>\n")
          }
        }
        buf.write_string("  </trk>\n")
      }
    }
  }
  buf.write_string("</gpx>\n")
  buf.to_string()
}
